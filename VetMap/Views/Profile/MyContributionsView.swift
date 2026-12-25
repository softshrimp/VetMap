import SwiftUI
import UIKit

struct MyContributionsView: View {
    @ObservedObject private var auth = AuthViewModel.shared
    @State private var store = MyContributionsStore()

    var body: some View {
        Group {
            if auth.authState == .signedIn, let userID = auth.user?.uid {
                MyContributionList(store: store, userID: userID)
                    .id(userID)
            } else {
                ContentUnavailableView("登入後查看投稿", systemImage: "person.crop.circle")
            }
        }
        .navigationTitle("我的投稿及更正")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: auth.user?.uid) {
            await store.refresh(userID: auth.authState == .signedIn ? auth.user?.uid : nil)
        }
        .onChange(of: auth.authState) { _, state in
            if state != .signedIn { store.clearSession() }
        }
        .onDisappear { store.clearSession() }
    }
}

private struct MyContributionList: View {
    let store: MyContributionsStore
    let userID: String

    var body: some View {
        List {
            if store.ownerUserID != userID || (store.isLoading && store.items.isEmpty) {
                Section {
                    VStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { _ in
                            ShimmerRow()
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }
                .accessibilityLabel("載入投稿…")
            } else {
                if let error = store.errorMessage {
                    Section {
                        EmptyStateView(
                            icon: "exclamationmark.triangle",
                            title: "未能載入投稿記錄",
                            subtitle: LocalizedStringKey(String(localized: error)),
                            action: (
                                label: "重新載入",
                                action: {
                                    Task { await store.refresh(userID: userID) }
                                }
                            )
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .appBanner()
                    }
                }
                if store.items.isEmpty && store.errorMessage == nil {
                    Section {
                        EmptyStateView(
                            icon: "tray",
                            title: "尚未有投稿或舉報",
                            subtitle: "你提交的新增診所、評價、報價或資料更正都會顯示於此。"
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .appReveal()
                    }
                }
                ForEach(Array(store.items.enumerated()), id: \.element.id) { index, item in
                    NavigationLink {
                        MyContributionDetailView(item: item, ownerUserID: userID)
                    } label: {
                        MyContributionRow(item: item)
                    }
                    .appStaggeredEntrance(index: index)
                    .appListRow()
                }
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appMotion(value: store.items.map(\.id))
        .appMotion(value: store.errorMessage)
        .refreshable { await store.refresh(userID: userID) }
    }
}

private func contributionStatusTint(_ status: ModerationStatus) -> Color {
    switch status {
    case .pending: AppTheme.warning
    case .approved: .green
    case .rejected: .secondary
    }
}

private struct MyContributionRow: View {
    let item: MyContribution

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.title).font(.headline).lineLimit(2)
            HStack {
                Text(item.kind.title)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(item.statusTitle)
                    .appChip(tint: contributionStatusTint(item.status), isFilled: false)
            }
            .font(.caption)
            Text(item.submittedAt, format: .dateTime.year().month().day().hour().minute())
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}

private struct MyContributionDetailView: View {
    let item: MyContribution
    let ownerUserID: String
    @ObservedObject private var auth = AuthViewModel.shared

    var body: some View {
        Group {
            if auth.authState == .signedIn, auth.user?.uid == ownerUserID {
                List {
                    MyContributionStatusSection(item: item)
                    Section("提交內容") {
                        Text(item.title).font(.headline)
                        if !item.details.isEmpty { Text(item.details).textSelection(.enabled) }
                    }
                    MyContributionFollowUpSection(item: item)
                }
                .scrollContentBackground(.hidden)
                .organicBackground()
            } else {
                ContentUnavailableView("登入後查看投稿", systemImage: "person.crop.circle")
            }
        }
        .navigationTitle("投稿詳情")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct MyContributionStatusSection: View {
    let item: MyContribution
    @State private var copiedReference = false

    var body: some View {
        Section("審核進度") {
            LabeledContent("類別") { Text(item.kind.title) }
            LabeledContent("狀態") {
                Text(item.statusTitle)
                    .appChip(tint: contributionStatusTint(item.status), isFilled: false)
            }
            LabeledContent("提交時間") {
                Text(item.submittedAt, format: .dateTime.year().month().day().hour().minute())
                    .monospacedDigit()
            }
            if let resolvedAt = item.resolvedAt {
                LabeledContent("處理時間") {
                    Text(resolvedAt, format: .dateTime.year().month().day().hour().minute())
                        .monospacedDigit()
                }
            }
            LabeledContent("參考編號") {
                Button {
                    UIPasteboard.general.string = item.referenceID
                    Haptics.success()
                    copiedReference = true
                } label: {
                    HStack(spacing: 4) {
                        Text(item.referenceID)
                            .font(.caption)
                            .monospaced()
                        Image(systemName: copiedReference ? "checkmark.circle.fill" : "doc.on.doc")
                            .font(.caption2)
                            .foregroundStyle(copiedReference ? .green : AppTheme.primary)
                            .contentTransition(.symbolEffect(.replace))
                    }
                }
                .buttonStyle(.borderless)
                .appSnappyMotion(value: copiedReference)
                .accessibilityLabel("複製參考編號 \(item.referenceID)")
            }
        }
    }
}

private struct MyContributionFollowUpSection: View {
    let item: MyContribution

    var body: some View {
        Section {
            if let clinicID = item.clinicID {
                NavigationLink {
                    MyContributionClinicDestination(clinicID: clinicID)
                } label: {
                    Label("開啟相關診所", systemImage: "cross.case")
                }
            }
            if let url = item.followUpURL {
                Link(destination: url) {
                    Label("電郵跟進此記錄", systemImage: "envelope")
                }
            }
        } header: {
            Text("跟進")
        } footer: {
            Text("跟進電郵會自動帶入參考編號。")
        }
    }
}

private struct MyContributionClinicDestination: View {
    let clinicID: String
    @State private var clinic: VetClinic?
    @State private var isLoading = true
    @State private var loadFailed = false

    var body: some View {
        Group {
            if let clinic {
                ClinicDetailView(clinic: clinic)
            } else if isLoading {
                ScrollView {
                    VStack(spacing: 12) {
                        ShimmerRow()
                        ShimmerRow()
                    }
                    .padding(16)
                }
                .accessibilityLabel("載入診所…")
            } else {
                ContentUnavailableView {
                    Label("暫時無法開啟診所", systemImage: "cross.case")
                } description: {
                    if loadFailed {
                        Text("請檢查網絡後重試。")
                    } else {
                        Text("此診所尚未公開，或已從公開目錄移除。")
                    }
                } actions: {
                    Button("重新載入") {
                        Haptics.light()
                        Task { await load() }
                    }
                }
            }
        }
        .task { await load() }
    }

    private func load() async {
        isLoading = true
        loadFailed = false
        defer { isLoading = false }
        do {
            await ModerationStore.shared.refreshPublicState()
            let clinics = try await FirebaseService.shared.fetchClinics()
            clinic = clinics.first {
                $0.id == clinicID && !ModerationStore.shared.removedClinicIDs.contains($0.id)
            }
        } catch {
            loadFailed = true
            CrashReporting.recordError(error, domain: "MyContributionClinicDestination.load")
        }
    }
}
