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
        case .list:   String(localized: "列表")
        case .grid:   String(localized: "格覽")
        case .detail: String(localized: "詳細")
        }
    }
}

struct ClinicListView: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    @ObservedObject private var authViewModel = AuthViewModel.shared
    @State private var viewModel = ClinicsViewModel()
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
        if horizontalSizeClass == .regular {
            ipadLayout
        } else {
            iphoneLayout
        }
    }

    // MARK: - Layouts

    private var iphoneLayout: some View {
        NavigationStack {
            clinicListContent
                .navigationTitle("獸醫診所")
                .navigationBarTitleDisplayMode(.large)
                .searchable(text: $viewModel.filter.query, prompt: "搜尋診所、地區、服務")
                .onSubmit(of: .search) { Analytics.searchPerformed(viewModel.filter.query) }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
                                rawViewMode = viewMode.next.rawValue
                            }
                        } label: {
                            Image(systemName: viewMode.next.icon)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .accessibilityLabel("切換為\(viewMode.next.label)模式")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { requestAddClinic() } label: {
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
                .navigationTitle("獸醫診所")
                .navigationBarTitleDisplayMode(.large)
                .searchable(text: $viewModel.filter.query, prompt: "搜尋診所、地區、服務")
                .onSubmit(of: .search) { Analytics.searchPerformed(viewModel.filter.query) }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
                                rawViewMode = viewMode.next.rawValue
                            }
                        } label: {
                            Image(systemName: viewMode.next.icon)
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .accessibilityLabel("切換為\(viewMode.next.label)模式")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { requestAddClinic() } label: {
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
                PetStateView(.sleeping, "選擇診所") { Text("從列表中選擇一間診所以查看詳情") }
            }
        }
    }

    // MARK: - Content

    private var clinicListContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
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
            .padding(.bottom, 24)

            Text("診所目錄由 VetMap 建立或經授權使用，並由 VetMap 整理及審核。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 8)
        }
        .refreshable { await viewModel.retryLoad() }
        .background(AppTheme.screenBackground)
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
    }

    private var resultsSummary: some View {
        HStack {
            Text(resultCountText)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText())
                .appMotion(value: resultCountText)
                .opacity(viewModel.isFirstLoad ? 0 : 1)
                .accessibilityHidden(viewModel.isFirstLoad)
            Spacer()
            Text(viewModel.filter.activeDescription)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 2)
    }

    private var resultCountText: String {
        viewModel.filter.isActive
            ? String(localized: "\(viewModel.filteredClinics.count) / \(viewModel.clinics.count) 間診所")
            : String(localized: "\(viewModel.filteredClinics.count) 間診所")
    }

    @ViewBuilder
    private var storageErrorBanner: some View {
        if let err = viewModel.storageError {
            StatusBanner(message: err, systemImage: "externaldrive.badge.exclamationmark")
        }
    }

    // MARK: - Clinic Rows (3 modes)

    @ViewBuilder
    private var clinicRows: some View {
        if viewModel.isFirstLoad {
            ClinicListSkeleton()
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
            .appMotion(value: viewModel.filteredClinics.map(\.id))
        }
    }

    @ViewBuilder
    private func clinicButton<Label: View>(_ clinic: VetClinic, @ViewBuilder label: () -> Label) -> some View {
        Button { clinicForDetail = clinic } label: { label() }
            .buttonStyle(PressableCardStyle())
            .appReveal()
            .overlay(alignment: .topLeading) {
                if viewModel.isPinned(clinic.id) {
                    Image(systemName: "pin.fill")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(5)
                        .background(AppTheme.primary, in: Circle())
                        .offset(x: 6, y: 6)
                        .accessibilityLabel("已置頂")
                }
            }
            .accessibilityLabel(
                [clinic.name, clinic.availabilityLabel(at: viewModel.availabilityNow), clinic.address]
                    .compactMap { $0 }
                    .joined(separator: ", ")
            )
            .accessibilityHint("開啟診所詳情")
            .accessibilitySortPriority(1)
    }

    private var noApprovedClinicsView: some View {
        EmptyStateView(
            title: "暫未有已審核診所",
            subtitle: "你可以提交診所資料，經管理員審核後會公開。",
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
            title: "無法載入診所資料",
            message: LocalizedStringKey(message),
            retryLabel: "重試",
            onRetry: { Task { await viewModel.retryLoad() } }
        )
        .padding(.top, 20)
    }

    private var emptyState: some View {
        EmptyStateView(
            mood: .searching,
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
        .padding(.vertical, 8)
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

            ClinicAvailabilityBadge(clinic: clinic, compact: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .appCard()
    }
}

#Preview {
    ClinicListView()
}
