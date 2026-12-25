import SwiftUI

struct PetVisitsView: View {
    let petID: String
    @ObservedObject private var store = PetCareStore.shared
    @State private var showsNewVisit = false

    var body: some View {
        List {
            if store.recordsAreLoading && store.visits.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        ShimmerRow()
                        ShimmerRow()
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }
                .accessibilityLabel("正在載入紀錄…")
                .appReveal()
            }
            if let message = store.recordsErrorMessage {
                PetCareMessageRow(message: message)
                    .appBanner()
            }
            ForEach(Array(store.visits.enumerated()), id: \.element.id) { index, visit in
                NavigationLink {
                    PetVisitDetailView(petID: petID, visitID: visit.id)
                } label: {
                    PetVisitRow(reason: visit.reason, clinic: visit.clinicName, date: visit.date, status: visit.status)
                }
                .appStaggeredEntrance(index: index)
                .appListRow()
            }
            if store.visits.isEmpty && !store.recordsAreLoading {
                Text("暫時沒有看診紀錄")
                    .foregroundStyle(.secondary)
                    .appReveal()
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appMotion(value: store.visits.map(\.id))
        .appMotion(value: store.recordsAreLoading)
        .navigationTitle("看診準備及紀錄")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("新增", systemImage: "plus") {
                    Haptics.light()
                    showsNewVisit = true
                }
                .disabled(!store.canEditSelectedPet)
            }
        }
        .sheet(isPresented: $showsNewVisit) { PetVisitEditor(petID: petID, visit: nil).id(store.userID) }
        .modifier(PetCareSessionGuard(sessionID: store.userID, petID: petID, requiresSelectedPet: true))
    }
}

private struct PetVisitRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let reason: String
    let clinic: String
    let date: Date
    let status: PetVisitStatus

    var body: some View {
        let isDark = colorScheme == .dark
        let isPastPlanned = status == .planned && date < Date()
        let badgeColor: Color = status == .completed
            ? .green
            : (isPastPlanned ? (isDark ? AppTheme.primaryDarkText : AppTheme.warning) : (isDark ? AppTheme.primaryDarkText : AppTheme.primary))
        let badgeLabel: LocalizedStringResource = isPastPlanned ? LocalizedStringResource("已過日期") : status.title
        let badgeIcon: String = status == .completed
            ? "checkmark.circle.fill"
            : (isPastPlanned ? "clock.badge.exclamationmark" : "calendar")

        VStack(alignment: .leading, spacing: 5) {
            Text(reason).font(.headline)
            if !clinic.isEmpty { Text(clinic).font(.subheadline).foregroundStyle(.secondary) }
            HStack {
                Text(date, format: .dateTime.year().month().day())
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Spacer()
                Label(badgeLabel, systemImage: badgeIcon)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(badgeColor)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        badgeColor.opacity(isDark ? 0.22 : 0.12),
                        in: Capsule()
                    )
            }
        }
    }
}

private struct PetVisitDetailView: View {
    let petID: String
    let visitID: String
    @ObservedObject private var store = PetCareStore.shared
    @State private var showsEdit = false
    @State private var showsDelete = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let visit = store.visits.first(where: { $0.id == visitID }) {
                PetVisitDetailsSection(visit: visit)
                if let pet = store.selectedPet {
                    NavigationLink("選擇及分享看診摘要") { PetVisitShareView(pet: pet, visit: visit) }
                }
                if store.canEditSelectedPet {
                    Button("編輯") {
                        Haptics.light()
                        showsEdit = true
                    }
                    Button("刪除此紀錄", role: .destructive) {
                        Haptics.warning()
                        showsDelete = true
                    }
                }
            } else {
                Text("紀錄已移除，或你已沒有檢視權限。")
            }
            if let errorMessage { PetCareMessageRow(message: errorMessage) }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .navigationTitle("看診紀錄")
        .sheet(isPresented: $showsEdit) {
            if let visit = store.visits.first(where: { $0.id == visitID }) {
                PetVisitEditor(petID: petID, visit: visit).id(store.userID)
            }
        }
        .confirmationDialog("確定刪除此私人紀錄？", isPresented: $showsDelete, titleVisibility: .visible) {
            Button("刪除", role: .destructive) {
                Haptics.medium()
                Task {
                    do { try await store.removeRecord(id: visitID, collection: "visits", petID: petID); dismiss() }
                    catch {
                        Haptics.warning()
                        errorMessage = PetCareUIError.message(for: error)
                    }
                }
            }
            Button("取消", role: .cancel) {}
        }
    }
}

private struct PetVisitDetailsSection: View {
    let visit: PetVisit

    var body: some View {
        Section {
            LabeledContent("狀態") { Text(visit.status.title) }
            LabeledContent("看診日期") { Text(visit.date, format: .dateTime.year().month().day().hour().minute()) }
            PetCareTextDetail(title: "看診原因", value: visit.reason)
            if !visit.clinicName.isEmpty { PetCareTextDetail(title: "診所", value: visit.clinicName) }
            if !visit.questions.isEmpty { PetCareTextDetail(title: "想問獸醫的問題", value: visit.questions) }
            if !visit.notes.isEmpty { PetCareTextDetail(title: "看診後備註", value: visit.notes) }
        }
    }
}

private struct PetVisitEditor: View {
    let petID: String
    let visit: PetVisit?
    private let sessionID: String?
    @ObservedObject private var store = PetCareStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var clinic: String
    @State private var reason: String
    @State private var questions: String
    @State private var notes: String
    @State private var status: PetVisitStatus
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(petID: String, visit: PetVisit?) {
        self.petID = petID
        self.visit = visit
        sessionID = PetCareStore.shared.userID
        _date = State(initialValue: visit?.date ?? Date())
        _clinic = State(initialValue: visit?.clinicName ?? "")
        _reason = State(initialValue: visit?.reason ?? "")
        _questions = State(initialValue: visit?.questions ?? "")
        _notes = State(initialValue: visit?.notes ?? "")
        _status = State(initialValue: visit?.status ?? .planned)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("看診安排") {
                    DatePicker("看診日期", selection: $date)
                    Picker("狀態", selection: $status) {
                        ForEach(PetVisitStatus.allCases) { Text($0.title).tag($0) }
                    }
                    .onChange(of: status) { _, _ in Haptics.selection() }
                    TextField("診所（選填）", text: $clinic)
                    TextField("看診原因", text: $reason, axis: .vertical).lineLimit(2...4)
                }
                PetVisitNotesFields(questions: $questions, notes: $notes)
                if let errorMessage { PetCareMessageRow(message: errorMessage) }
            }
            .scrollDismissesKeyboard(.immediately)
            .disabled(isSaving || !store.canEditSelectedPet)
            .scrollContentBackground(.hidden)
        .organicBackground()
        .navigationTitle("看診紀錄")
            .toolbar {
                PetCareEditorToolbar(
                    isSaving: isSaving,
                    canSave: store.canEditSelectedPet && !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    cancel: { dismiss() },
                    save: { Task { await save() } }
                )
            }
            .interactiveDismissDisabled(isSaving)
        }
        .modifier(PetCareSessionGuard(sessionID: sessionID, petID: petID, requiresSelectedPet: true))
    }

    private func save() async {
        guard let uid = store.userID else { return }
        isSaving = true
        defer { isSaving = false }
        let now = Date()
        let value = PetVisit(id: visit?.id ?? UUID().uuidString, createdBy: visit?.createdBy ?? uid,
                             updatedBy: uid, createdAt: visit?.createdAt ?? now, updatedAt: now,
                             date: date, clinicName: clinic, reason: reason, questions: questions,
                             notes: notes, status: status)
        do {
            try await store.saveVisit(value, petID: petID)
            Haptics.success()
            dismiss()
        } catch {
            Haptics.warning()
            errorMessage = PetCareUIError.message(for: error)
        }
    }
}

private struct PetVisitNotesFields: View {
    @Binding var questions: String
    @Binding var notes: String

    var body: some View {
        Section("準備及備註") {
            TextField("想問獸醫的問題", text: $questions, axis: .vertical).lineLimit(4...8)
            TextField("看診後備註", text: $notes, axis: .vertical).lineLimit(4...8)
            Text("此處是你的私人筆記，不是正式病歷；醫療安排請以獸醫指示為準。")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }
}

private struct PetVisitShareView: View {
    let pet: PetProfile
    let visit: PetVisit
    @ObservedObject private var store = PetCareStore.shared
    @State private var includesQuestions = true
    @State private var includesNotes = false
    @State private var includesHealth = false

    var body: some View {
        Form {
            Section("選擇分享內容") {
                Toggle("包括想問獸醫的問題", isOn: $includesQuestions)
                    .onChange(of: includesQuestions) { _, _ in Haptics.selection() }
                Toggle("包括看診後備註", isOn: $includesNotes)
                    .onChange(of: includesNotes) { _, _ in Haptics.selection() }
                Toggle("包括過敏及用藥資料", isOn: $includesHealth)
                    .onChange(of: includesHealth) { _, _ in Haptics.selection() }
                Text("分享後，接收者可能保留或再傳送副本；請先檢查下方預覽。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("摘要預覽") {
                Text(summary)
                    .textSelection(.enabled)
                    .appSnappyMotion(value: summary)
            }
            ShareLink(item: summary) { Label("分享這份摘要", systemImage: "square.and.arrow.up") }
        }
        .navigationTitle("分享看診摘要")
        .modifier(PetCareSessionGuard(sessionID: store.userID, petID: pet.id, requiresSelectedPet: true))
    }

    private var summary: String {
        var lines = [String(localized: "VetMap 私人看診摘要"), pet.name,
                     visit.date.formatted(date: .abbreviated, time: .shortened), visit.clinicName,
                     String(localized: "看診原因：\(visit.reason)")]
        if includesQuestions { lines.append(String(localized: "想問獸醫的問題：\(visit.questions)")) }
        if includesNotes { lines.append(String(localized: "看診後備註：\(visit.notes)")) }
        if includesHealth {
            lines.append(String(localized: "照顧者填寫的過敏資料：\(pet.allergies)"))
            lines.append(String(localized: "照顧者填寫的用藥資料：\(pet.medications)"))
        }
        lines.append(String(localized: "此摘要由照顧者自行整理，並非正式病歷。"))
        return lines.joined(separator: "\n\n")
    }
}
