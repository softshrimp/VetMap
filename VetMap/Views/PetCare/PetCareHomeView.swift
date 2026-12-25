import SwiftUI

struct PetCareHomeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var store = PetCareStore.shared
    @State private var showsNewPet = false

    var body: some View {
        List {
            if let message = store.errorMessage {
                PetCareMessageRow(message: message)
                    .appBanner()
            }
            if store.isLoading && store.pets.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        ShimmerRow()
                        ShimmerRow()
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }
                .accessibilityLabel("正在載入寵物資料…")
                .appReveal()
            }
            if store.userID == nil {
                Text("請先登入，才可使用私人寵物照顧紀錄。")
            } else {
                Section("我的寵物") {
                    ForEach(Array(store.pets.enumerated()), id: \.element.id) { index, pet in
                        NavigationLink {
                            PetCareDetailView(petID: pet.id)
                        } label: {
                            PetProfileRow(name: pet.name, species: pet.species, isShared: pet.memberIds.count > 1)
                        }
                        .appStaggeredEntrance(index: index)
                        .appListRow()
                    }
                    if store.pets.isEmpty && !store.isLoading {
                        Text("加入第一隻寵物，集中整理看診、支出及照顧安排。")
                            .foregroundStyle(.secondary)
                            .appReveal()
                    }
                    Button {
                        Haptics.light()
                        showsNewPet = true
                    } label: {
                        Label("加入寵物", systemImage: "plus.circle.fill")
                            .fontWeight(.semibold)
                            .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                    }
                    NavigationLink("接受家人邀請") { JoinPetCareSharingView() }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .animation(nil, value: store.userID)
        .appMotion(value: store.pets.map(\.id))
        .appMotion(value: store.isLoading)
        .appMotion(value: store.errorMessage)
        .navigationTitle("寵物照顧")
        .refreshable { store.refresh() }
        .task { store.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: .petCareSharingDidChange)) { _ in store.refresh() }
        .sheet(isPresented: $showsNewPet) { PetProfileEditor(pet: nil).id(store.userID) }
        .onChange(of: store.userID) { showsNewPet = false }
    }
}

private struct PetProfileRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let name: String
    let species: PetSpecies
    let isShared: Bool

    var body: some View {
        let isDark = colorScheme == .dark
        let primaryTint = isDark ? AppTheme.primaryDarkText : AppTheme.primary
        let accentTint = AppTheme.chipForeground(for: AppTheme.accent, colorScheme: colorScheme)
        HStack(spacing: 12) {
            Image(systemName: species.symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(primaryTint)
                .frame(width: 42, height: 42)
                .background(
                    LinearGradient(
                        colors: [AppTheme.primary.opacity(isDark ? 0.28 : 0.18), AppTheme.primary.opacity(isDark ? 0.14 : 0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                        .stroke(primaryTint.opacity(isDark ? 0.36 : 0.24), lineWidth: 1)
                )
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.headline)
                Text(species.title).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isShared {
                Label("已共享", systemImage: "person.2.fill")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(accentTint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppTheme.accent.opacity(isDark ? 0.24 : 0.12), in: Capsule())
                    .appPop()
                    .accessibilityLabel("已與家人分享")
            }
        }
        .padding(.vertical, 4)
    }
}

struct PetCareDetailView: View {
    let petID: String
    @ObservedObject private var store = PetCareStore.shared
    @State private var showsEdit = false
    @State private var showsDelete = false
    @State private var isDeleting = false
    @State private var deletionError: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let pet = store.selectedPet, pet.id == petID {
                PetProfileSummarySection(pet: pet)
                PetCareDestinationsSection(petID: pet.id, canEdit: store.canEditSelectedPet)
                Section("家人共同照顧") {
                    NavigationLink("管理分享權限") {
                        PetCareSharingView(petID: pet.id, ownerID: pet.ownerId,
                                           memberIDs: pet.memberIds, editorIDs: pet.editorIds)
                    }
                }
                PetProfileActionsSection(canEdit: store.canEditSelectedPet,
                                         isOwner: pet.isOwner(userID: store.userID), isDeleting: isDeleting,
                                         edit: {
                                             Haptics.light()
                                             showsEdit = true
                                         },
                                         delete: {
                                             Haptics.warning()
                                             showsDelete = true
                                         })
            } else {
                ContentUnavailableView("未能開啟寵物資料", systemImage: "pawprint", description: Text("請返回清單重新載入，或確認分享權限仍然有效。"))
            }
            if let message = store.recordsErrorMessage { PetCareMessageRow(message: message) }
            if let deletionError { PetCareMessageRow(message: deletionError) }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .disabled(isDeleting)
        .navigationTitle(store.selectedPet?.id == petID ? store.selectedPet?.name ?? "" : "")
        .task(id: petID) { store.selectPet(id: petID) }
        .sheet(isPresented: $showsEdit) {
            if let pet = store.selectedPet { PetProfileEditor(pet: pet).id(store.userID) }
        }
        .confirmationDialog("刪除這隻寵物及所有私人紀錄？", isPresented: $showsDelete, titleVisibility: .visible) {
            Button("永久刪除", role: .destructive) {
                Haptics.medium()
                Task { await deleteProfile() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("看診、支出、提醒及分享權限會一併刪除，家人亦無法再存取。此操作無法復原。")
        }
    }

    private func deleteProfile() async {
        isDeleting = true
        defer { isDeleting = false }
        do { try await store.deleteProfile(id: petID); dismiss() }
        catch { deletionError = String(localized: "未能完成刪除，請檢查網絡及擁有者權限後重試。") }
    }
}

private struct PetProfileActionsSection: View {
    let canEdit: Bool
    let isOwner: Bool
    let isDeleting: Bool
    let edit: () -> Void
    let delete: () -> Void

    var body: some View {
        if !canEdit || isOwner {
            Section {
                if !canEdit { Label("你目前只有檢視權限", systemImage: "eye") }
                if isOwner {
                    Button("編輯寵物資料", action: edit)
                    Button("刪除寵物及全部照顧紀錄", role: .destructive, action: delete)
                    if isDeleting { ProgressView("正在刪除私人資料…") }
                }
            }
        } else {
            Section {
                Button("編輯寵物資料", action: edit)
            }
        }
    }
}

private struct PetProfileSummarySection: View {
    let pet: PetProfile

    var body: some View {
        Section("寵物資料") {
            LabeledContent("種類") { Text(pet.species.title) }
            if let birthDate = pet.birthDate {
                LabeledContent {
                    Text(birthDate, format: .dateTime.year().month().day())
                } label: {
                    Text(pet.birthDateIsEstimated ? LocalizedStringResource("估計出生日期") : LocalizedStringResource("出生日期"))
                }
            }
            if let weight = pet.weightKilograms {
                LabeledContent("體重（公斤）") { Text(weight, format: .number.precision(.fractionLength(0...2))) }
            }
            if !pet.usualClinic.isEmpty { LabeledContent("常用診所", value: pet.usualClinic) }
            if !pet.allergies.isEmpty { PetCareTextDetail(title: "照顧者填寫的過敏資料", value: pet.allergies) }
            if !pet.medications.isEmpty { PetCareTextDetail(title: "照顧者填寫的用藥資料", value: pet.medications) }
        }
    }
}

private struct PetCareDestinationsSection: View {
    @Environment(\.colorScheme) private var colorScheme
    let petID: String
    let canEdit: Bool

    var body: some View {
        let iconTint = colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary
        Section("照顧工具") {
            NavigationLink { PetVisitsView(petID: petID) } label: {
                Label { Text("看診準備及紀錄") } icon: { Image(systemName: "cross.case").foregroundStyle(iconTint) }
            }
            NavigationLink { PetExpensesView(petID: petID) } label: {
                Label { Text("私人支出簿") } icon: { Image(systemName: "dollarsign.circle").foregroundStyle(iconTint) }
            }
            NavigationLink { PetRemindersView(petID: petID) } label: {
                Label { Text("照顧提醒") } icon: { Image(systemName: "bell.badge").foregroundStyle(iconTint) }
            }
            NavigationLink { PetAttachmentsView(petID: petID, canEdit: canEdit) } label: {
                Label { Text("私人附件") } icon: { Image(systemName: "paperclip").foregroundStyle(iconTint) }
            }
        }
    }
}

struct PetProfileEditor: View {
    let pet: PetProfile?
    private let sessionID: String?
    @ObservedObject private var store = PetCareStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PetProfileDraft
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(pet: PetProfile?) {
        self.pet = pet
        sessionID = PetCareStore.shared.userID
        _draft = State(initialValue: PetProfileDraft(pet: pet))
    }

    var body: some View {
        NavigationStack {
            Form {
                PetProfileIdentityFields(draft: $draft)
                PetProfileHealthFields(draft: $draft)
                Section {
                    Text("不清楚的資料可留空。請依照獸醫指示記錄用藥，不要用此處自行決定藥量。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let errorMessage { PetCareMessageRow(message: errorMessage) }
            }
            .scrollDismissesKeyboard(.immediately)
            .disabled(isSaving || store.userID == nil)
            .navigationTitle(pet == nil ? Text("加入寵物") : Text("編輯寵物資料"))
            .toolbar {
                PetCareEditorToolbar(
                    isSaving: isSaving,
                    canSave: store.userID != nil && !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    cancel: { dismiss() },
                    save: { Task { await save() } }
                )
            }
            .interactiveDismissDisabled(isSaving)
        }
        .modifier(PetCareSessionGuard(sessionID: sessionID, petID: pet?.id))
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await store.saveProfile(draft, existing: pet)
            Haptics.success()
            dismiss()
        } catch {
            Haptics.warning()
            errorMessage = PetCareUIError.message(for: error)
        }
    }
}

private struct PetProfileIdentityFields: View {
    @Binding var draft: PetProfileDraft

    var body: some View {
        Section("基本資料") {
            TextField("寵物名稱", text: $draft.name)
            Picker("種類", selection: $draft.species) {
                ForEach(PetSpecies.allCases) { species in Text(species.title).tag(species) }
            }
            .onChange(of: draft.species) { _, _ in Haptics.selection() }
            Toggle("填寫出生日期", isOn: $draft.hasBirthDate)
                .onChange(of: draft.hasBirthDate) { _, _ in Haptics.selection() }
            if draft.hasBirthDate {
                DatePicker("出生日期", selection: $draft.birthDate, in: ...Date(), displayedComponents: .date)
                    .appReveal()
                Toggle("這是估計日期", isOn: $draft.birthDateIsEstimated)
                    .appReveal()
            }
            TextField("體重（公斤，選填）", text: $draft.weight).keyboardType(.decimalPad)
            TextField("常用診所（選填）", text: $draft.usualClinic)
        }
        .appSnappyMotion(value: draft.hasBirthDate)
    }
}

private struct PetProfileHealthFields: View {
    @Binding var draft: PetProfileDraft

    var body: some View {
        Section("照顧者自行記錄") {
            TextField("過敏資料（選填）", text: $draft.allergies, axis: .vertical).lineLimit(3...6)
            TextField("獸醫指示的用藥及備註（選填）", text: $draft.medications, axis: .vertical).lineLimit(3...6)
        }
    }
}

struct PetCareEditorToolbar: ToolbarContent {
    let isSaving: Bool
    let canSave: Bool
    let cancel: () -> Void
    let save: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) { Button("取消", action: cancel).disabled(isSaving) }
        ToolbarItem(placement: .confirmationAction) {
            Button(action: save) {
                if isSaving { ProgressView() }
                else { Text("儲存") }
            }
            .disabled(isSaving || !canSave)
        }
    }
}

struct PetCareMessageRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let message: String
    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(.subheadline)
            .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.warning)
            .appReveal()
    }
}

struct PetCareTextDetail: View {
    let title: LocalizedStringResource
    let value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).textSelection(.enabled)
        }
    }
}

enum PetCareUIError {
    static func message(for error: Error) -> String {
        if let error = error as? PetCareError { return error.localizedDescription }
        return String(localized: "未能儲存，請檢查網絡及編輯權限後重試；未收到伺服器確認前不會當作成功。")
    }
}

struct PetCareSessionGuard: ViewModifier {
    let sessionID: String?
    var petID: String?
    var requiresSelectedPet = false
    @ObservedObject private var store = PetCareStore.shared
    @Environment(\.dismiss) private var dismiss

    func body(content: Content) -> some View {
        Group {
            if sessionID != nil, store.userID == sessionID,
               petID == nil || store.pets.contains(where: { $0.id == petID }),
               !requiresSelectedPet || store.selectedPet?.id == petID {
                content
            } else {
                ContentUnavailableView("私人資料已關閉", systemImage: "lock", description: Text("帳戶或分享權限已更改，請返回寵物清單。"))
                    .toolbar { Button("關閉") { dismiss() } }
            }
        }
    }
}
