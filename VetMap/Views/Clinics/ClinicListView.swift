import SwiftUI

private enum ClinicBrowseMode: String, CaseIterable {
    case list, grid, detail

    var next: ClinicBrowseMode {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    var icon: String {
        switch self {
        case .list:   "list.bullet"
        case .grid:   "square.grid.2x2"
        case .detail: "rectangle.stack"
        }
    }

    var label: String {
        switch self {
        case .list:   "列表"
        case .grid:   "格覽"
        case .detail: "詳細"
        }
    }
}

struct ClinicListView: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(TabBarCollapseController.self) private var tabBarController: TabBarCollapseController?
    @ObservedObject private var authViewModel = AuthViewModel.shared
    @State private var viewModel = ClinicsViewModel()
    @State private var discovery = ClinicDiscoveryStore.shared
    @State private var showComparison = false
    @State private var showEmergencyContacts = false
    @State private var clinicForDetail: VetClinic?
    @State private var isAddingClinic = false
    @State private var showLogin = false
    @State private var addClinicAfterLogin = false
    @State private var didAuthenticateForAddClinic = false
    @AppStorage("clinicViewMode") private var rawViewMode = ClinicBrowseMode.detail.rawValue
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var viewMode: ClinicBrowseMode {
        ClinicBrowseMode(rawValue: rawViewMode) ?? .detail
    }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                ipadLayout
            } else {
                iphoneLayout
            }
        }
        .sheet(isPresented: $showComparison) { ClinicComparisonView() }
        .sheet(isPresented: $showEmergencyContacts) { EmergencyContactsView() }
        .onChange(of: viewModel.clinics) { _, clinics in
            discovery.refreshComparisons(from: clinics.filter { !viewModel.removedIDs.contains($0.id) })
        }
        .onChange(of: viewModel.removedIDs) { _, removedIDs in
            discovery.removeComparisons(clinicIDs: removedIDs)
        }
    }

    // MARK: - Layouts

    private var iphoneLayout: some View {
        NavigationStack {
            clinicListContent
                .navigationTitle("獸醫診所 (\(viewModel.filteredClinics.count))")
                .navigationBarTitleDisplayMode(.large)
                .searchable(text: $viewModel.filter.query, prompt: "搜尋診所、地區、服務")
                .onSubmit(of: .search) { Analytics.searchPerformed(viewModel.filter.query) }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Haptics.selection()
                            withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                                rawViewMode = viewMode.next.rawValue
                            }
                        } label: {
                            Image(systemName: viewMode.next.icon)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .accessibilityLabel("切換為\(viewMode.next.label)模式")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Haptics.light()
                            requestAddClinic()
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("新增診所")
                    }
                }
                .sheet(item: $clinicForDetail) { clinic in
                    ClinicDetailView(clinic: clinic)
                }
                .sheet(isPresented: $isAddingClinic) {
                    AddClinicView(
                        successMessage: "已送出，待審核",
                        existingClinics: viewModel.duplicateCandidateClinics
                    ) { clinic in
                        await viewModel.submitClinicForModeration(clinic)
                    }
                }
                .fullScreenCover(
                    isPresented: $showLogin,
                    onDismiss: addClinicLoginDidDismiss
                ) {
                    LoginView(authViewModel: authViewModel)
                }
                .onChange(of: authViewModel.authState) { _, _ in
                    addClinicAuthenticationDidChange()
                }
                .onChange(of: authViewModel.user?.uid) { _, _ in
                    addClinicAuthenticationDidChange()
                }
        }
    }

    private var ipadLayout: some View {
        NavigationSplitView {
            clinicListContent
                .navigationTitle("獸醫診所 (\(viewModel.filteredClinics.count))")
                .navigationBarTitleDisplayMode(.large)
                .searchable(text: $viewModel.filter.query, prompt: "搜尋診所、地區、服務")
                .onSubmit(of: .search) { Analytics.searchPerformed(viewModel.filter.query) }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            Haptics.selection()
                            withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                                rawViewMode = viewMode.next.rawValue
                            }
                        } label: {
                            Image(systemName: viewMode.next.icon)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .accessibilityLabel("切換為\(viewMode.next.label)模式")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            Haptics.light()
                            requestAddClinic()
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("新增診所")
                    }
                }
                .sheet(isPresented: $isAddingClinic) {
                    AddClinicView(
                        successMessage: "已送出，待審核",
                        existingClinics: viewModel.duplicateCandidateClinics
                    ) { clinic in
                        await viewModel.submitClinicForModeration(clinic)
                    }
                }
                .fullScreenCover(
                    isPresented: $showLogin,
                    onDismiss: addClinicLoginDidDismiss
                ) {
                    LoginView(authViewModel: authViewModel)
                }
                .onChange(of: authViewModel.authState) { _, _ in
                    addClinicAuthenticationDidChange()
                }
                .onChange(of: authViewModel.user?.uid) { _, _ in
                    addClinicAuthenticationDidChange()
                }
        } detail: {
            if let clinic = clinicForDetail {
                NavigationStack { ClinicDetailView(clinic: clinic) }
            } else {
                ContentUnavailableView(
                    "選擇診所",
                    systemImage: "cross.case",
                    description: Text("從列表中選擇一間診所以查看詳情")
                )
            }
        }
    }

    // MARK: - Content

    private var clinicListContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                ClinicDiscoveryShortcuts(
                    comparisonCount: discovery.comparisonClinics.count,
                    onCompare: { showComparison = true },
                    onOfflineContacts: { showEmergencyContacts = true }
                )
                filterBar
                storageErrorBanner
                resultsSummary
                clinicRows
                    .appReveal()
            }
            .appMotion(value: viewModel.isLoading)
            .appMotion(value: viewModel.storageError)
            .appMotion(value: viewModel.networkError)
            .appMotion(value: viewModel.filteredClinics.map(\.id))
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 96)
        }
        .trackFloatingTabBarScroll(tabBarController)
        .refreshable { await viewModel.retryLoad() }
        .organicBackground()
        .onAppear {
            Task {
                await viewModel.loadClinics()
                if AppLaunchFlags.autoPresentClinic, clinicForDetail == nil {
                    clinicForDetail = viewModel.filteredClinics.first
                }
            }
        }
    }

    // MARK: - Subviews

    private var filterBar: some View {
        ClinicFilterControls(filter: $viewModel.filter)
            .accessibilityLabel("診所篩選")
    }

    private var resultsSummary: some View {
        let isDark = colorScheme == .dark
        let resetTint = isDark ? AppTheme.primaryDarkText : AppTheme.primary

        return HStack(spacing: 8) {
            Text(resultCountText)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText())
                .appSnappyMotion(value: viewModel.filteredClinics.count)

            Spacer(minLength: 4)

            if viewModel.filter.isActive {
                Button {
                    Haptics.light()
                    withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                        viewModel.filter = ClinicSearchFilter()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.caption2.weight(.bold))
                        Text("重設")
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(resetTint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(AppTheme.primary.opacity(isDark ? 0.24 : 0.11), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("重設所有篩選")
                .appPop()
            } else {
                Text(viewModel.filter.activeDescription)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .appSnappyMotion(value: viewModel.filter.activeDescription)
            }
        }
        .padding(.horizontal, 2)
        .appSnappyMotion(value: viewModel.filter.isActive)
    }

    private var resultCountText: String {
        viewModel.filter.isActive
            ? "\(viewModel.filteredClinics.count) / \(viewModel.clinics.count) 間診所"
            : "\(viewModel.filteredClinics.count) 間診所"
    }

    @ViewBuilder
    private var storageErrorBanner: some View {
        if let err = viewModel.storageError {
            Label(err, systemImage: "externaldrive.badge.exclamationmark")
                .font(.footnote.weight(.medium))
                .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.warning)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard(fill: AppTheme.warning.opacity(colorScheme == .dark ? 0.20 : 0.12), stroke: AppTheme.warning.opacity(colorScheme == .dark ? 0.35 : 0.22))
                .appBanner()
        }
    }

    // MARK: - Clinic Rows (3 modes)

    @ViewBuilder
    private var clinicRows: some View {
        if viewModel.clinics.isEmpty && viewModel.isLoading {
            VStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { _ in
                    ShimmerRow()
                }
            }
            .padding(.top, 8)
            .accessibilityLabel("正在載入診所資料")
            .appReveal()
        } else if viewModel.clinics.isEmpty {
            if let networkError = viewModel.networkError {
                dataLoadErrorView(networkError)
            } else {
                noApprovedClinicsView
            }
        } else if viewModel.filteredClinics.isEmpty {
            emptyState
        } else {
            Group {
                switch viewMode {
                case .list:
                    LazyVStack(spacing: 8) {
                        ForEach(viewModel.filteredClinics) { clinic in
                            clinicButton(clinic) { ClinicSlimRow(clinic: clinic) }
                        }
                    }
                case .grid:
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                        spacing: 12
                    ) {
                        ForEach(viewModel.filteredClinics) { clinic in
                            clinicButton(clinic) { ClinicGridCard(clinic: clinic) }
                        }
                    }
                case .detail:
                    LazyVStack(spacing: 10) {
                        ForEach(viewModel.filteredClinics) { clinic in
                            clinicButton(clinic) { ClinicListRowView(clinic: clinic) }
                        }
                    }
                }
            }
            .appSnappyMotion(value: viewMode)
            .appMotion(value: viewModel.filteredClinics.map(\.id))
        }
    }

    @ViewBuilder
    private func clinicButton<Label: View>(_ clinic: VetClinic, @ViewBuilder label: () -> Label) -> some View {
        Button { clinicForDetail = clinic } label: { label() }
            .buttonStyle(.plain)
            .appListRow()
            .overlay(alignment: .topLeading) {
                if viewModel.isPinned(clinic.id) {
                    Image(systemName: "pin.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(5)
                        .background(AppTheme.primary, in: Circle())
                        .overlay(Circle().stroke(Color.white.opacity(0.85), lineWidth: 1.5))
                        .offset(x: 6, y: 6)
                        .appPop()
                        .accessibilityLabel("已置頂")
                }
            }
            .accessibilityLabel(
                "\(clinic.name), \(clinic.address)"
            )
            .accessibilityHint("開啟診所詳情")
            .accessibilitySortPriority(1)
            .contextMenu {
                Button {
                    Haptics.selection()
                    discovery.toggleComparison(clinic)
                } label: {
                    SwiftUI.Label(
                        discovery.isComparing(clinic.id) ? "移除比較" : "加入比較",
                        systemImage: discovery.isComparing(clinic.id) ? "minus.circle" : "plus.rectangle.on.rectangle"
                    )
                }
                .disabled(!discovery.canCompare(clinic.id))
            }
    }

    private var noApprovedClinicsView: some View {
        EmptyStateView(
            icon: "cross.case.fill",
            title: "暫未有已審核診所",
            subtitle: "你可以提交診所資料，經管理員審核後會公開。",
            actionIcon: "plus",
            action: ("新增診所", requestAddClinic)
        )
        .padding(.top, 20)
    }

    private func requestAddClinic() {
        guard authViewModel.authState == .signedIn,
              let userID = authViewModel.user?.uid,
              !userID.isEmpty else {
            addClinicAfterLogin = true
            didAuthenticateForAddClinic = false
            showLogin = true
            return
        }
        isAddingClinic = true
    }

    private func addClinicAuthenticationDidChange() {
        guard addClinicAfterLogin,
              authViewModel.authState == .signedIn,
              let userID = authViewModel.user?.uid,
              !userID.isEmpty else {
            return
        }
        didAuthenticateForAddClinic = true
        showLogin = false
    }

    private func addClinicLoginDidDismiss() {
        guard addClinicAfterLogin else { return }
        defer {
            addClinicAfterLogin = false
            didAuthenticateForAddClinic = false
        }
        guard didAuthenticateForAddClinic,
              authViewModel.authState == .signedIn,
              let userID = authViewModel.user?.uid,
              !userID.isEmpty else {
            return
        }
        isAddingClinic = true
    }

    private func dataLoadErrorView(_ message: String) -> some View {
        ErrorRetryView(
            icon: "wifi.slash",
            title: "無法載入診所資料",
            message: LocalizedStringKey(message),
            retryLabel: "重試",
            onRetry: { Task { await viewModel.retryLoad() } }
        )
        .padding(.top, 20)
    }

    private var emptyState: some View {
        EmptyStateView(
            icon: "magnifyingglass",
            title: "找不到相關診所",
            subtitle: "試試放寬篩選，或改用地區、服務項目搜尋。",
            action: viewModel.filter.isActive
                ? ("清除篩選", { viewModel.filter = ClinicSearchFilter() })
                : nil
        )
    }
}

// MARK: - List mode: slim row

private struct ClinicSlimRow: View {
    let clinic: VetClinic

    var body: some View {
        HStack(spacing: 10) {
            ClinicAvatar(name: clinic.name, size: 36, font: .subheadline)

            VStack(alignment: .leading, spacing: 2) {
                Text(clinic.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(clinic.address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                ClinicAvailabilityBadge(clinic: clinic, compact: true)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.forward")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .appCard()
    }
}

// MARK: - Grid mode: compact card

private struct ClinicGridCard: View {
    let clinic: VetClinic

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ClinicAvatar(name: clinic.name, size: 48, font: .title3)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 4)

            Text(clinic.name)
                .font(.caption.weight(.semibold))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)

            ClinicAvailabilityBadge(clinic: clinic, compact: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .appCard()
    }
}

#Preview {
    ClinicListView()
}
