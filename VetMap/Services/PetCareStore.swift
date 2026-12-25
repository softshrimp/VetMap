import Combine
import Foundation

#if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
#endif
#if canImport(FirebaseFunctions)
import FirebaseFunctions
#endif

@MainActor
final class PetCareStore: ObservableObject {
    static let shared = PetCareStore()

    @Published private(set) var pets: [PetProfile] = []
    @Published private(set) var selectedPet: PetProfile?
    @Published private(set) var visits: [PetVisit] = []
    @Published private(set) var expenses: [PetExpense] = []
    @Published private(set) var reminders: [PetReminder] = []
    @Published private(set) var userID: String?
    @Published private(set) var isLoading = false
    @Published private(set) var recordsAreLoading = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var recordsErrorMessage: String?
    @Published private(set) var notificationMessage: String?
    @Published private(set) var notificationsEnabled = false
    @Published private(set) var monthTotals = PetExpenseTotals(expenses: [], interval: nil)
    @Published private(set) var yearTotals = PetExpenseTotals(expenses: [], interval: nil)

    private var generation = 0
    private var profileGeneration = 0
    private var recordGeneration = 0
    private var selectedPetID: String?
    private var awaitingCollections = Set<String>()
    private var recordErrors: [String: String] = [:]
    private var notificationOptIn = false
    private var notificationGeneration = 0

    #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
    private var authListener: AuthStateDidChangeListenerHandle?
    private var profileListener: ListenerRegistration?
    private var recordListeners: [ListenerRegistration] = []
    private var firestore: Firestore? {
        guard FirebaseApp.app() != nil else { return nil }
        return Firestore.firestore()
    }
    #endif

    private init() {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        guard FirebaseApp.app() != nil else { return }
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let uid = user?.uid
            Task { @MainActor [weak self] in self?.changeAccount(to: uid) }
        }
        #endif
    }

    var canEditSelectedPet: Bool { selectedPet?.canEdit(userID: userID) == true }

    func refresh() {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        guard FirebaseApp.app() != nil else {
            errorMessage = PetCareError.unavailable.localizedDescription
            return
        }
        let uid = Auth.auth().currentUser?.uid
        if uid != userID { changeAccount(to: uid) }
        else { observeProfiles() }
        #else
        errorMessage = PetCareError.unavailable.localizedDescription
        #endif
    }

    func selectPet(id: String) {
        guard selectedPetID != id || recordListenersAreEmpty else { return }
        stopRecords()
        selectedPetID = id
        selectedPet = pets.first { $0.id == id }
        guard selectedPet != nil else { return }
        observeRecords()
    }

    func clearSelection() { stopRecords() }

    func resetSession() { changeAccount(to: nil) }

    func saveProfile(_ draft: PetProfileDraft, existing: PetProfile?) async throws {
        try draft.validate()
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        let (db, uid, token) = try session()
        let now = Date()
        let reference = db.collection("petProfiles").document(existing?.id ?? UUID().uuidString)
        if let existing {
            guard pets.first(where: { $0.id == existing.id })?.canEdit(userID: uid) == true else {
                throw PetCareError.notAllowed
            }
            let weight = try draft.validatedWeight()
            var data: [String: Any] = [
                "name": draft.name.trimmingCharacters(in: .whitespacesAndNewlines),
                "species": draft.species.rawValue,
                "birthDateIsEstimated": draft.hasBirthDate && draft.birthDateIsEstimated,
                "allergies": draft.allergies,
                "medications": draft.medications,
                "usualClinic": draft.usualClinic,
                "updatedAt": Timestamp(date: now)
            ]
            if draft.hasBirthDate { data["birthDate"] = Timestamp(date: draft.birthDate) }
            else { data["birthDate"] = FieldValue.delete() }
            data["weightKilograms"] = weight.map { $0 as Any } ?? FieldValue.delete()
            try await reference.updateData(data)
        } else {
            let profile = PetProfile(
                id: reference.documentID, ownerId: uid, memberIds: [uid], editorIds: [uid],
                name: draft.name.trimmingCharacters(in: .whitespacesAndNewlines), species: draft.species,
                birthDate: draft.hasBirthDate ? draft.birthDate : nil,
                birthDateIsEstimated: draft.hasBirthDate && draft.birthDateIsEstimated,
                weightKilograms: try draft.validatedWeight(), allergies: draft.allergies,
                medications: draft.medications, usualClinic: draft.usualClinic,
                createdAt: now, updatedAt: now
            )
            try await reference.setData(Firestore.Encoder().encode(profile))
        }
        try checkSession(uid, token: token)
        #else
        throw PetCareError.unavailable
        #endif
    }

    func deleteProfile(id: String) async throws {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseFunctions)
        let (_, uid, token) = try session()
        guard pets.first(where: { $0.id == id })?.isOwner(userID: uid) == true else { throw PetCareError.notAllowed }
        _ = try await Functions.functions(region: "asia-east1")
            .httpsCallable("deletePetProfile").call(["petID": id])
        try checkSession(uid, token: token)
        pets.removeAll { $0.id == id }
        if selectedPetID == id { stopRecords() }
        await PetCareNotifications.shared.remove(petID: id, userID: uid)
        #else
        throw PetCareError.unavailable
        #endif
    }

    func saveVisit(_ visit: PetVisit, petID: String) async throws {
        guard !visit.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              visit.reason.count <= 200, visit.clinicName.count <= 200,
              visit.questions.count <= 4_000, visit.notes.count <= 4_000 else { throw PetCareError.invalidRecord }
        try await saveRecord(visit, id: visit.id, collection: "visits", petID: petID)
    }

    func saveExpense(_ expense: PetExpense, petID: String) async throws {
        guard !expense.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              expense.title.count <= 200, expense.notes.count <= 4_000,
              expense.currency == "HKD", (0...1_000_000_000).contains(expense.estimatedCents),
              expense.actualCents.map({ (0...1_000_000_000).contains($0) }) ?? true else { throw PetCareError.invalidRecord }
        try await saveRecord(expense, id: expense.id, collection: "expenses", petID: petID)
    }

    func saveReminder(_ reminder: PetReminder, petID: String) async throws {
        guard !reminder.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              reminder.title.count <= 200, reminder.notes.count <= 4_000 else { throw PetCareError.invalidRecord }
        guard reminder.status != .active || reminder.dueAt > Date() else { throw PetCareError.futureReminderRequired }
        try await saveRecord(reminder, id: reminder.id, collection: "reminders", petID: petID)
        await syncNotifications()
    }

    func complete(_ reminder: PetReminder, petID: String) async throws {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        let (db, uid, token) = try editingSession(petID: petID)
        let now = Date()
        let collection = db.collection("petProfiles").document(petID).collection("reminders")
        let reference = collection.document(reminder.id)
        let nextID = UUID().uuidString
        _ = try await db.runTransaction { transaction, errorPointer in
            do {
                let snapshot = try transaction.getDocument(reference)
                var completed = try snapshot.data(as: PetReminder.self)
                guard completed.status == .active else { return nil }
                completed.status = .completed
                completed.completedAt = now
                completed.completedBy = uid
                completed.updatedBy = uid
                completed.updatedAt = now
                transaction.setData(try Firestore.Encoder().encode(completed), forDocument: reference)
                if let nextDate = completed.repeatRule.nextDate(after: max(completed.dueAt, now)) {
                    let next = PetReminder(
                        id: nextID, createdBy: uid, updatedBy: uid, createdAt: now, updatedAt: now,
                        title: completed.title, notes: completed.notes, dueAt: nextDate,
                        repeatRule: completed.repeatRule, status: .active, completedAt: nil, completedBy: nil
                    )
                    transaction.setData(try Firestore.Encoder().encode(next), forDocument: collection.document(nextID))
                }
                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
        try checkSession(uid, token: token)
        await syncNotifications()
        #else
        throw PetCareError.unavailable
        #endif
    }

    func snooze(_ reminder: PetReminder, until date: Date, petID: String) async throws {
        guard let userID else { throw PetCareError.signInRequired }
        var edited = reminder
        edited.dueAt = date
        edited.status = .active
        edited.updatedBy = userID
        edited.updatedAt = Date()
        edited.completedAt = nil
        edited.completedBy = nil
        try await saveReminder(edited, petID: petID)
    }

    func cancel(_ reminder: PetReminder, petID: String) async throws {
        guard let userID else { throw PetCareError.signInRequired }
        var edited = reminder
        edited.status = .cancelled
        edited.completedAt = nil
        edited.completedBy = nil
        edited.updatedBy = userID
        edited.updatedAt = Date()
        try await saveReminder(edited, petID: petID)
    }

    func removeRecord(id: String, collection: String, petID: String) async throws {
        guard ["visits", "expenses", "reminders"].contains(collection) else { throw PetCareError.invalidRecord }
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        let (db, uid, token) = try editingSession(petID: petID)
        try await db.collection("petProfiles").document(petID).collection(collection).document(id).delete()
        try checkSession(uid, token: token)
        if collection == "reminders" { await syncNotifications() }
        #else
        throw PetCareError.unavailable
        #endif
    }

    func enableNotifications() async {
        let token = generation
        do {
            let allowed = try await PetCareNotifications.shared.requestPermission()
            guard token == generation else { return }
            notificationsEnabled = allowed
            notificationOptIn = allowed
            if let userID { UserDefaults.standard.set(allowed, forKey: "petCare.notifications.\(userID)") }
            notificationMessage = allowed ? nil : String(localized: "提醒已儲存，但通知未獲允許；可到系統設定開啟。")
            if allowed { await syncNotifications() }
        } catch {
            guard token == generation else { return }
            notificationMessage = String(localized: "未能啟用通知；照顧安排仍會保留在清單。")
        }
    }

    func refreshNotificationPermission() async {
        let token = generation
        let allowed = await PetCareNotifications.shared.isAuthorized()
        guard token == generation else { return }
        notificationsEnabled = allowed && notificationOptIn
        if notificationsEnabled { await syncNotifications() }
    }

    func disableNotifications() async {
        notificationGeneration &+= 1
        notificationOptIn = false
        notificationsEnabled = false
        guard let userID else { return }
        UserDefaults.standard.set(false, forKey: "petCare.notifications.\(userID)")
        await PetCareNotifications.shared.removeAccount(userID)
    }

    func refreshExpenseTotals() {
        let calendar = Calendar.current
        monthTotals = PetExpenseTotals(expenses: expenses, interval: calendar.dateInterval(of: .month, for: Date()))
        yearTotals = PetExpenseTotals(expenses: expenses, interval: calendar.dateInterval(of: .year, for: Date()))
    }

    private var recordListenersAreEmpty: Bool {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        recordListeners.isEmpty
        #else
        true
        #endif
    }

    private func changeAccount(to uid: String?) {
        generation &+= 1
        notificationGeneration &+= 1
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        profileListener?.remove()
        profileListener = nil
        #endif
        stopRecords()
        pets = []
        userID = uid
        errorMessage = nil
        notificationMessage = nil
        notificationsEnabled = false
        notificationOptIn = uid.map { UserDefaults.standard.bool(forKey: "petCare.notifications.\($0)") } ?? false
        PetCareNotifications.shared.retainAccount(uid)
        if uid != nil { observeProfiles() }
    }

    private func stopRecords() {
        recordGeneration &+= 1
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        recordListeners.forEach { $0.remove() }
        recordListeners = []
        #endif
        selectedPetID = nil
        selectedPet = nil
        visits = []
        expenses = []
        reminders = []
        recordsErrorMessage = nil
        recordsAreLoading = false
        awaitingCollections = []
        recordErrors = [:]
        refreshExpenseTotals()
    }

    private func observeProfiles() {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        profileListener?.remove()
        profileGeneration &+= 1
        guard let db = firestore, let uid = userID else { return }
        let token = generation
        let profileToken = profileGeneration
        isLoading = true
        errorMessage = nil
        profileListener = db.collection("petProfiles").whereField("memberIds", arrayContains: uid)
            .addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
                Task { @MainActor [weak self] in
                    guard let self, self.matchesSession(uid, token: token),
                          self.profileGeneration == profileToken else { return }
                    if error != nil {
                        self.pets = []
                        self.stopRecords()
                        self.isLoading = false
                        self.errorMessage = String(localized: "未能載入私人寵物資料，請檢查網絡及服務權限後重試。")
                        return
                    }
                    guard let snapshot else { return }
                    guard !snapshot.metadata.hasPendingWrites else { return }
                    guard !snapshot.metadata.isFromCache else {
                        let requestedPetID = self.selectedPetID
                        self.pets = []
                        self.stopRecords()
                        self.selectedPetID = requestedPetID
                        self.isLoading = false
                        self.errorMessage = String(localized: "需要連線確認私人資料權限；暫不顯示離線快取。")
                        return
                    }
                    do {
                        let oldIDs = Set(self.pets.map(\.id))
                        self.pets = try snapshot.documents.filter { $0.data()["deletionRequestedAt"] == nil }
                            .map { try $0.data(as: PetProfile.self) }
                            .filter { $0.memberIds.contains(uid) }
                            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                        let removedIDs = oldIDs.subtracting(self.pets.map(\.id))
                        for id in removedIDs {
                            PetCareNotifications.shared.invalidate(petID: id, userID: uid)
                            Task { await PetCareNotifications.shared.remove(petID: id, userID: uid) }
                        }
                        if let id = self.selectedPetID {
                            self.selectedPet = self.pets.first { $0.id == id }
                            if self.selectedPet == nil { self.stopRecords() }
                            else if self.recordListenersAreEmpty { self.observeRecords() }
                        }
                        self.errorMessage = nil
                    } catch {
                        self.pets = []
                        self.stopRecords()
                        self.errorMessage = String(localized: "部分寵物資料未能讀取，請稍後重新載入。")
                    }
                    self.isLoading = false
                }
            }
        #endif
    }

    private func observeRecords() {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        guard let db = firestore, let uid = userID, let petID = selectedPetID else { return }
        let token = generation
        let recordToken = recordGeneration
        awaitingCollections = ["visits", "expenses", "reminders"]
        recordsAreLoading = true
        for collection in awaitingCollections {
            let listener = db.collection("petProfiles").document(petID).collection(collection)
                .addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
                    Task { @MainActor [weak self] in
                        guard let self, self.matchesSession(uid, token: token),
                              self.recordGeneration == recordToken, self.selectedPetID == petID else { return }
                        guard error == nil, let snapshot else {
                            self.clearRecords(collection: collection)
                            self.awaitingCollections.remove(collection)
                            self.recordsAreLoading = !self.awaitingCollections.isEmpty
                            self.recordErrors[collection] = String(localized: "未能載入照顧紀錄，請檢查網絡及分享權限後重試。")
                            self.recordsErrorMessage = self.recordErrors.values.first
                            if collection == "reminders" { await PetCareNotifications.shared.remove(petID: petID, userID: uid) }
                            return
                        }
                        guard !snapshot.metadata.hasPendingWrites else { return }
                        guard !snapshot.metadata.isFromCache else {
                            self.clearRecords(collection: collection)
                            self.awaitingCollections.remove(collection)
                            self.recordsAreLoading = !self.awaitingCollections.isEmpty
                            self.recordErrors[collection] = String(localized: "需要連線確認私人資料權限；暫不顯示離線快取。")
                            self.recordsErrorMessage = self.recordErrors.values.first
                            return
                        }
                        do {
                            switch collection {
                            case "visits": self.visits = try snapshot.documents.map { try $0.data(as: PetVisit.self) }.sorted { $0.date > $1.date }
                            case "expenses":
                                self.expenses = try snapshot.documents.map { try $0.data(as: PetExpense.self) }.sorted { $0.date > $1.date }
                                self.refreshExpenseTotals()
                            default:
                                self.reminders = try snapshot.documents.map { try $0.data(as: PetReminder.self) }.sorted { $0.dueAt < $1.dueAt }
                                await self.syncNotifications()
                            }
                            self.awaitingCollections.remove(collection)
                            self.recordsAreLoading = !self.awaitingCollections.isEmpty
                            self.recordErrors[collection] = nil
                            self.recordsErrorMessage = self.recordErrors.values.first
                        } catch {
                            self.clearRecords(collection: collection)
                            self.recordErrors[collection] = String(localized: "部分照顧紀錄未能讀取，請稍後重新載入。")
                            self.recordsErrorMessage = self.recordErrors.values.first
                            self.awaitingCollections.remove(collection)
                            self.recordsAreLoading = !self.awaitingCollections.isEmpty
                        }
                    }
                }
            recordListeners.append(listener)
        }
        #endif
    }

    private func clearRecords(collection: String) {
        switch collection {
        case "visits": visits = []
        case "expenses": expenses = []; refreshExpenseTotals()
        default: reminders = []
        }
    }

    private func syncNotifications() async {
        guard let petID = selectedPetID, let uid = userID else { return }
        notificationGeneration &+= 1
        let notificationToken = notificationGeneration
        let token = generation
        let recordToken = recordGeneration
        let records = reminders.filter { $0.status == .active && $0.dueAt > Date() }
        await PetCareNotifications.shared.remove(petID: petID, userID: uid)
        guard generation == token, recordGeneration == recordToken,
              notificationGeneration == notificationToken, notificationOptIn else { return }
        do {
            for reminder in records.prefix(20) {
                guard generation == token, recordGeneration == recordToken,
                      notificationGeneration == notificationToken, notificationOptIn else { return }
                try await PetCareNotifications.shared.schedule(reminder, petID: petID, userID: uid)
                guard generation == token, notificationOptIn else {
                    await PetCareNotifications.shared.remove(petID: petID, userID: uid)
                    return
                }
            }
            if records.count > 20 {
                notificationMessage = String(localized: "本機只安排這隻寵物最近 20 項通知；其餘安排仍保留在清單。")
            }
        } catch {
            guard generation == token else { return }
            notificationMessage = String(localized: "紀錄已儲存，但部分本機通知未能安排；請重新開啟提醒頁重試。")
        }
    }

    private func saveRecord<T: Encodable>(_ record: T, id: String, collection: String, petID: String) async throws {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        let (db, uid, token) = try editingSession(petID: petID)
        let data = try Firestore.Encoder().encode(record)
        guard data["updatedBy"] as? String == uid else { throw PetCareError.accountChanged }
        try await db.collection("petProfiles").document(petID).collection(collection).document(id).setData(data)
        try checkSession(uid, token: token)
        #else
        throw PetCareError.unavailable
        #endif
    }

    #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
    private func session() throws -> (Firestore, String, Int) {
        guard let db = firestore else { throw PetCareError.unavailable }
        guard let uid = userID, Auth.auth().currentUser?.uid == uid else { throw PetCareError.signInRequired }
        return (db, uid, generation)
    }

    private func editingSession(petID: String) throws -> (Firestore, String, Int) {
        let context = try session()
        guard pets.first(where: { $0.id == petID })?.canEdit(userID: context.1) == true else { throw PetCareError.notAllowed }
        return context
    }

    private func checkSession(_ uid: String, token: Int) throws {
        guard matchesSession(uid, token: token) else { throw PetCareError.accountChanged }
    }

    private func matchesSession(_ uid: String, token: Int) -> Bool {
        generation == token && userID == uid && Auth.auth().currentUser?.uid == uid
    }
    #endif
}
