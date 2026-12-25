import SwiftUI

struct PetRemindersView: View {
    let petID: String
    @ObservedObject private var store = PetCareStore.shared
    @State private var showsNewReminder = false
    @State private var editingReminder: PetReminder?
    @State private var postponingReminder: PetReminder?
    @State private var busyID: String?
    @State private var errorMessage: String?

    var body: some View {
        List {
            PetReminderPermissionSection(store: store)
            if let message = store.recordsErrorMessage {
                PetCareMessageRow(message: message)
                    .appBanner()
            }
            if let errorMessage {
                PetCareMessageRow(message: errorMessage)
                    .appBanner()
            }
            if store.recordsAreLoading && store.reminders.isEmpty {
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
            ForEach(Array(store.reminders.enumerated()), id: \.element.id) { index, reminder in
                PetReminderRow(reminder: reminder, canEdit: store.canEditSelectedPet,
                               isBusy: busyID == reminder.id,
                               complete: {
                                   perform(reminder, hapticSuccess: true) {
                                       try await store.complete(reminder, petID: petID)
                                   }
                               },
                               snooze: {
                                   Haptics.light()
                                   postponingReminder = reminder
                               },
                               edit: {
                                   Haptics.light()
                                   editingReminder = reminder
                               },
                               cancel: {
                                   perform(reminder, hapticSuccess: false) {
                                       try await store.cancel(reminder, petID: petID)
                                   }
                               })
                .appStaggeredEntrance(index: index)
                .appListRow()
            }
            if store.reminders.isEmpty && !store.recordsAreLoading {
                Text("暫時沒有照顧提醒")
                    .foregroundStyle(.secondary)
                    .appReveal()
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appMotion(value: store.reminders.map { "\($0.id)-\($0.status.rawValue)" })
        .appMotion(value: store.recordsAreLoading)
        .navigationTitle("照顧提醒")
        .task { await store.refreshNotificationPermission() }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("新增", systemImage: "plus") {
                    Haptics.light()
                    showsNewReminder = true
                }
                .disabled(!store.canEditSelectedPet)
            }
        }
        .sheet(isPresented: $showsNewReminder) { PetReminderEditor(petID: petID, reminder: nil).id(store.userID) }
        .sheet(item: $editingReminder) { PetReminderEditor(petID: petID, reminder: $0).id(store.userID) }
        .sheet(item: $postponingReminder) { PetReminderSnoozeView(petID: petID, reminder: $0).id(store.userID) }
        .modifier(PetCareSessionGuard(sessionID: store.userID, petID: petID, requiresSelectedPet: true))
    }

    private func perform(
        _ reminder: PetReminder,
        hapticSuccess: Bool,
        action: @escaping @MainActor () async throws -> Void
    ) {
        guard busyID == nil else { return }
        busyID = reminder.id
        Task {
            defer { busyID = nil }
            do {
                try await action()
                if hapticSuccess { Haptics.success() } else { Haptics.medium() }
            } catch {
                Haptics.warning()
                errorMessage = PetCareUIError.message(for: error)
            }
        }
    }
}

private struct PetReminderPermissionSection: View {
    @ObservedObject var store: PetCareStore
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let primaryTint = colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary
        Section("這部裝置的通知") {
            Label {
                Text(store.notificationsEnabled ? LocalizedStringResource("本機提醒已開啟") : LocalizedStringResource("本機提醒未開啟"))
            } icon: {
                Image(systemName: store.notificationsEnabled ? "bell.fill" : "bell.slash")
                    .foregroundStyle(store.notificationsEnabled ? primaryTint : .secondary)
                    .contentTransition(.symbolEffect(.replace))
            }
            if !store.notificationsEnabled {
                Button("允許本機提醒") {
                    Haptics.light()
                    Task { await store.enableNotifications() }
                }
                Button("開啟系統通知設定") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            } else {
                Button("關閉本機提醒") {
                    Haptics.light()
                    Task { await store.disableNotifications() }
                }
            }
            if let message = store.notificationMessage { PetCareMessageRow(message: message) }
        }
        .appSnappyMotion(value: store.notificationsEnabled)
    }
}

private struct PetReminderRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let reminder: PetReminder
    let canEdit: Bool
    let isBusy: Bool
    let complete: () -> Void
    let snooze: () -> Void
    let edit: () -> Void
    let cancel: () -> Void

    private enum Urgency {
        case overdue, dueSoon, normal
    }

    private func urgency(at now: Date) -> Urgency {
        guard reminder.status == .active else { return .normal }
        let remaining = reminder.dueAt.timeIntervalSince(now)
        if remaining < 0 { return .overdue }
        if remaining <= 86_400 { return .dueSoon }
        return .normal
    }

    private var statusSymbol: String {
        switch reminder.status {
        case .active: "bell.badge"
        case .completed: "checkmark.circle.fill"
        case .cancelled: "xmark.circle"
        }
    }

    private var statusColor: Color {
        switch reminder.status {
        case .active: colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary
        case .completed: .green
        case .cancelled: .secondary
        }
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let warningTint = isDark ? AppTheme.primaryDarkText : AppTheme.warning
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let currentUrgency = urgency(at: context.date)
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 8) {
                    Text(reminder.title)
                        .font(.headline)
                        .strikethrough(reminder.status == .completed, color: .secondary)
                        .foregroundStyle(reminder.status == .completed ? .secondary : .primary)
                    Spacer()
                    if currentUrgency == .overdue {
                        Label("已逾期", systemImage: "exclamationmark.circle.fill")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.red)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.red.opacity(isDark ? 0.24 : 0.12), in: Capsule())
                            .appPop()
                    } else if currentUrgency == .dueSoon {
                        Label("24 小時內", systemImage: "clock.badge.exclamationmark")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(warningTint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(AppTheme.warning.opacity(isDark ? 0.24 : 0.12), in: Capsule())
                            .appPop()
                    } else {
                        Label(reminder.status.title, systemImage: statusSymbol)
                            .contentTransition(.symbolEffect(.replace))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(statusColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(statusColor.opacity(isDark ? 0.22 : 0.12), in: Capsule())
                    }
                }
                Text(reminder.dueAt, format: .dateTime.year().month().day().hour().minute())
                    .font(.subheadline.weight(currentUrgency == .overdue ? .semibold : .regular))
                    .monospacedDigit()
                    .foregroundStyle(currentUrgency == .overdue ? Color.red : (currentUrgency == .dueSoon ? warningTint : Color.secondary))
                if !reminder.notes.isEmpty { Text(reminder.notes).font(.subheadline) }
                Text(reminder.repeatRule.title).font(.caption).foregroundStyle(.secondary)
                if let completedAt = reminder.completedAt {
                    Label("已完成：\(completedAt.formatted(.dateTime.month().day().hour().minute()))", systemImage: "checkmark.circle.fill")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.green)
                        .appReveal()
                }
                if let completedBy = reminder.completedBy {
                    Text("完成者帳戶：\(completedBy)").font(.caption2).foregroundStyle(.secondary).textSelection(.enabled)
                }
                if canEdit && reminder.status == .active {
                    HStack(spacing: 8) {
                        Button(action: complete) {
                            if isBusy {
                                ProgressView().controlSize(.small)
                            } else {
                                Label("完成", systemImage: "checkmark")
                                    .font(.subheadline.weight(.semibold))
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.primary)

                        Button("稍後提醒", action: snooze)
                            .buttonStyle(.bordered)
                            .tint(isDark ? AppTheme.primaryDarkText : AppTheme.primary)

                        Spacer(minLength: 4)

                        Menu {
                            Button("編輯", action: edit)
                            Button("取消這項提醒", role: .destructive, action: cancel)
                        } label: {
                            Image(systemName: "ellipsis.circle")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .frame(width: 36, height: 36)
                                .contentShape(Circle())
                                .accessibilityLabel("更多提醒選項")
                        }
                    }
                    .disabled(isBusy)
                    .appReveal()
                }
            }
            .appSnappyMotion(value: reminder.status)
            .padding(.vertical, 4)
        }
    }
}

private struct PetReminderEditor: View {
    let petID: String
    let reminder: PetReminder?
    private let sessionID: String?
    @ObservedObject private var store = PetCareStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var notes: String
    @State private var dueAt: Date
    @State private var repeatRule: PetReminderRepeat
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(petID: String, reminder: PetReminder?) {
        self.petID = petID
        self.reminder = reminder
        sessionID = PetCareStore.shared.userID
        _title = State(initialValue: reminder?.title ?? "")
        _notes = State(initialValue: reminder?.notes ?? "")
        _dueAt = State(initialValue: reminder?.dueAt ?? Date().addingTimeInterval(3_600))
        _repeatRule = State(initialValue: reminder?.repeatRule ?? .none)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("照顧安排") {
                    TextField("提醒名稱", text: $title)
                    DatePicker("提醒時間", selection: $dueAt, in: Date()...)
                    Picker("重複", selection: $repeatRule) {
                        ForEach(PetReminderRepeat.allCases) { Text($0.title).tag($0) }
                    }
                    .onChange(of: repeatRule) { _, _ in Haptics.selection() }
                    TextField("備註（選填）", text: $notes, axis: .vertical).lineLimit(3...6)
                }
                Section {
                    Text("請自行輸入獸醫或你訂下的時間；VetMap 不會提供用藥劑量或治療建議。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if let errorMessage { PetCareMessageRow(message: errorMessage) }
            }
            .scrollDismissesKeyboard(.immediately)
            .disabled(isSaving || !store.canEditSelectedPet)
            .navigationTitle("照顧提醒")
            .toolbar {
                PetCareEditorToolbar(
                    isSaving: isSaving,
                    canSave: store.canEditSelectedPet && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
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
        let value = PetReminder(id: reminder?.id ?? UUID().uuidString, createdBy: reminder?.createdBy ?? uid,
                                updatedBy: uid, createdAt: reminder?.createdAt ?? now, updatedAt: now,
                                title: title, notes: notes, dueAt: dueAt, repeatRule: repeatRule,
                                status: .active, completedAt: nil, completedBy: nil)
        do {
            try await store.saveReminder(value, petID: petID)
            Haptics.success()
            dismiss()
        } catch {
            Haptics.warning()
            errorMessage = PetCareUIError.message(for: error)
        }
    }
}

private struct PetReminderSnoozeView: View {
    let petID: String
    let reminder: PetReminder
    @ObservedObject private var store = PetCareStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var date = Date().addingTimeInterval(3_600)
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Text(reminder.title).font(.headline)
                DatePicker("再次提醒時間", selection: $date, in: Date()...)
                if let errorMessage { PetCareMessageRow(message: errorMessage) }
            }
            .disabled(isSaving || !store.canEditSelectedPet)
            .navigationTitle("稍後提醒")
            .toolbar {
                PetCareEditorToolbar(isSaving: isSaving, canSave: store.canEditSelectedPet,
                                     cancel: { dismiss() }, save: { Task { await save() } })
            }
            .interactiveDismissDisabled(isSaving)
        }
        .modifier(PetCareSessionGuard(sessionID: store.userID, petID: petID, requiresSelectedPet: true))
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await store.snooze(reminder, until: date, petID: petID)
            Haptics.success()
            dismiss()
        } catch {
            Haptics.warning()
            errorMessage = PetCareUIError.message(for: error)
        }
    }
}
