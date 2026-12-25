import Foundation
import Observation

#if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
#endif

@MainActor @Observable
final class ClinicMaintenanceStore {
    private(set) var drafts: [ClinicAvailabilityDraft] = []
    private(set) var isBusy = false
    private(set) var errorMessage: String?
    private var generation = 0

    func reset() {
        generation &+= 1
        drafts = []
        errorMessage = nil
        isBusy = false
    }

    func load(clinicID: String) async {
        guard let uid = AuthViewModel.shared.user?.uid else { reset(); return }
        generation &+= 1
        let currentGeneration = generation
        isBusy = true
        errorMessage = nil
        defer { if currentGeneration == generation { isBusy = false } }
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        guard FirebaseApp.app() != nil else { return }
        do {
            let snapshot = try await Firestore.firestore().collection("clinicAvailabilityDrafts")
                .whereField("clinicId", isEqualTo: clinicID)
                .order(by: "createdAt", descending: true).limit(to: 30).getDocuments(source: .server)
            guard currentGeneration == generation, Auth.auth().currentUser?.uid == uid else { return }
            drafts = try snapshot.documents.map { try $0.data(as: ClinicAvailabilityDraft.self) }
        } catch {
            guard currentGeneration == generation, Auth.auth().currentUser?.uid == uid else { return }
            errorMessage = String(localized: "未能載入維護草稿，請確認管理權限及網絡。")
        }
        #else
        errorMessage = String(localized: "此版本未能連接資料維護服務。")
        #endif
    }

    func save(clinic: VetClinic, json: String, reason: String, basedOn: String?) async -> Bool {
        guard !isBusy, let uid = AuthViewModel.shared.user?.uid else { return false }
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 1_000, json.utf8.count <= 40_000 else {
            errorMessage = String(localized: "請填寫核實依據，並縮短過長的草稿。")
            return false
        }
        // Decode/semantic checks happen only when a future user presses Save.
        // A saved draft is not a claim that its source has been independently checked.
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let data = json.data(using: .utf8),
              let availability = try? decoder.decode(ClinicAvailability.self, from: data),
              availability.isCurrent(at: Date()) else {
            errorMessage = String(localized: "營業時間草稿格式或核實日期無效，不能儲存。")
            return false
        }
        let draft = ClinicAvailabilityDraft(
            id: UUID().uuidString, clinicId: clinic.id, clinicName: clinic.name,
            availabilityJSON: json, reason: trimmed, createdBy: uid, createdAt: Date(), basedOnDraftID: basedOn
        )
        let requestGeneration = generation
        isBusy = true
        errorMessage = nil
        defer { if requestGeneration == generation { isBusy = false } }
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        guard FirebaseApp.app() != nil else { return false }
        do {
            let encoded = try Firestore.Encoder().encode(draft)
            try await Firestore.firestore().collection("clinicAvailabilityDrafts").document(draft.id).setData(encoded)
            guard requestGeneration == generation, Auth.auth().currentUser?.uid == uid else { return false }
            drafts.insert(draft, at: 0)
            return true
        } catch {
            guard requestGeneration == generation, Auth.auth().currentUser?.uid == uid else { return false }
            errorMessage = String(localized: "未能儲存維護草稿，正式診所資料未有更改。")
            return false
        }
        #else
        errorMessage = String(localized: "此版本未能連接資料維護服務。")
        return false
        #endif
    }

    static func json(for availability: ClinicAvailability?) -> String {
        guard let availability else { return "" }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(availability) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}
