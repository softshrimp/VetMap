import SwiftUI

struct ClinicMaintenanceView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var clinics = ClinicsViewModel()
    @State private var status: ClinicMaintenanceStatus = .missing
    @State private var now = Date()
    @State private var query = ""

    private var filtered: [VetClinic] {
        clinics.clinics.filter {
            ClinicMaintenanceStatus.classify($0, at: now) == status &&
            (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.address.localizedCaseInsensitiveContains(query))
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        List {
            Section {
                Picker("維護狀態", selection: $status) {
                    ForEach(ClinicMaintenanceStatus.allCases) { status in Text(status.title).tag(status) }
                }
            }
            if let error = clinics.networkError {
                Section {
                    Label(error, systemImage: "wifi.exclamationmark")
                        .font(.footnote)
                        .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.warning)
                }
            }
            if clinics.isLoading && clinics.clinics.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { _ in
                            ShimmerRow()
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }
            } else if filtered.isEmpty {
                Section {
                    if !query.isEmpty {
                        EmptyStateView(
                            icon: "checklist",
                            title: "沒有符合的診所",
                            subtitle: "可切換維護狀態或清除搜尋關鍵字。",
                            actionIcon: "xmark.circle",
                            action: (
                                label: "清除搜尋",
                                action: { query = "" }
                            )
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    } else {
                        EmptyStateView(
                            icon: "checklist",
                            title: "沒有符合的診所",
                            subtitle: "可切換維護狀態查看其他分類。"
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }
            } else {
                Section {
                    ForEach(filtered) { clinic in
                        NavigationLink { ClinicMaintenanceDetailView(clinic: clinic) } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(clinic.name)
                                    .font(.subheadline.weight(.semibold))
                                Text(clinic.address).font(.caption).foregroundStyle(.secondary)
                                if let expiry = clinic.availability?.expiresAt {
                                    Text(expiry, format: .dateTime.year().month().day())
                                        .font(.caption)
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .appListRow()
                    }
                } header: {
                    Text("需要檢視：\(filtered.count) 間")
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appSnappyMotion(value: filtered.map(\.id))
        .appSnappyMotion(value: status)
        .onChange(of: status) { _, _ in Haptics.selection() }
        .navigationTitle("診所資料維護")
        .searchable(text: $query, prompt: "搜尋診所或地址")
        .task { await clinics.loadClinics(); now = Date() }
        .refreshable { await clinics.loadClinics(); now = Date() }
    }
}

private struct ClinicMaintenanceDetailView: View {
    @Environment(\.colorScheme) private var colorScheme
    let clinic: VetClinic
    @ObservedObject private var auth = AuthViewModel.shared
    @State private var store = ClinicMaintenanceStore()
    @State private var editorPresented = false
    @State private var selectedDraft: ClinicAvailabilityDraft?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            Section("正式資料") {
                Text(clinic.name)
                Text(clinic.address)
                if let hours = clinic.availability {
                    LabeledContent("來源", value: hours.sourceName)
                    Link("開啟官方來源", destination: hours.sourceURL)
                    LabeledContent("上次核實") { Text(hours.verifiedAt, format: .dateTime.year().month().day()).monospacedDigit() }
                    LabeledContent("有效期至") { Text(hours.expiresAt, format: .dateTime.year().month().day()).monospacedDigit() }
                    Text(hours.serviceNote).font(.footnote).textSelection(.enabled)
                } else {
                    Text("未有核實營業時間")
                    if let website = clinic.website, website.scheme?.lowercased() == "https" {
                        Link("開啟診所網站", destination: website)
                    }
                }
                Button("建立核實草稿") {
                    Haptics.light()
                    selectedDraft = nil
                    editorPresented = true
                }
            }
            Section {
                NavigationLink { AdminReportsView() } label: { Label("檢視用戶更正及舉報", systemImage: "flag") }
                Text("請核對分店、日期、午休、夜診及公眾假期安排；沒有來源的資料請維持未知。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("最近 30 份維護草稿") {
                if let error = store.errorMessage {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.warning)
                        .appBanner()
                }
                if store.isBusy {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("載入草稿…")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .appReveal()
                }
                ForEach(store.drafts) { draft in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(draft.reason).textSelection(.enabled)
                        Text(draft.createdAt, format: .dateTime.year().month().day().hour().minute())
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("以此草稿建立修訂") {
                            Haptics.light()
                            selectedDraft = draft
                            editorPresented = true
                        }
                    }
                    .appListRow()
                }
            }
            Section {
                Text("草稿僅作備存，不會即時改動正式診所資料。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appSnappyMotion(value: store.drafts.map(\.id))
        .appSnappyMotion(value: store.errorMessage)
        .navigationTitle("核實紀錄")
        .task(id: clinic.id) { await store.load(clinicID: clinic.id) }
        .refreshable { await store.load(clinicID: clinic.id) }
        .onChange(of: auth.user?.uid) { _, _ in store.reset(); dismiss() }
        .sheet(isPresented: $editorPresented) {
            ClinicMaintenanceDraftEditor(clinic: clinic, priorDraft: selectedDraft, store: store)
        }
    }
}

private struct ClinicMaintenanceDraftEditor: View {
    let clinic: VetClinic
    let priorDraft: ClinicAvailabilityDraft?
    let store: ClinicMaintenanceStore
    @State private var json = ""
    @State private var initialJSON = ""
    @State private var reason = ""
    @State private var showDiscardConfirmation = false
    @Environment(\.dismiss) private var dismiss

    private var hasUnsavedChanges: Bool {
        !reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || json != initialJSON
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("核實依據") {
                    TextField("官方來源、核實日期及更改原因", text: $reason, axis: .vertical)
                }
                Section("營業時間 JSON") {
                    TextEditor(text: $json).font(.system(.caption, design: .monospaced)).frame(minHeight: 280)
                }
                Section {
                    Text("須符合 ClinicAvailability JSON 格式。")
                        .font(.footnote).foregroundStyle(.secondary)
                    if let error = store.errorMessage {
                        Label(error, systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.warning)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .appSnappyMotion(value: store.errorMessage)
            .navigationTitle("維護草稿")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        if hasUnsavedChanges {
                            Haptics.warning()
                            showDiscardConfirmation = true
                        } else {
                            dismiss()
                        }
                    }
                    .disabled(store.isBusy)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存草稿") {
                        Task {
                            if await store.save(clinic: clinic, json: json, reason: reason, basedOn: priorDraft?.id) {
                                Haptics.success()
                                dismiss()
                            } else {
                                Haptics.warning()
                            }
                        }
                    }.disabled(store.isBusy || json.isEmpty || reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .confirmationDialog("確定放棄未儲存的維護草稿？", isPresented: $showDiscardConfirmation, titleVisibility: .visible) {
                Button("放棄更改", role: .destructive) { dismiss() }
                Button("繼續編輯", role: .cancel) {}
            }
            .onAppear {
                let template = priorDraft?.availabilityJSON ?? ClinicMaintenanceStore.json(for: clinic.availability)
                json = template
                initialJSON = template
            }
            .interactiveDismissDisabled(store.isBusy || hasUnsavedChanges)
        }
    }
}
