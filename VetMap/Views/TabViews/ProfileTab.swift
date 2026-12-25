import SwiftUI
import UIKit

/// App-wide feature flags. Premium/IAP is hidden for the free v1 launch because
/// no subscription products are configured in App Store Connect yet. Flip to
/// `true` once IAP products are live and the first subscription is in review.
enum FeatureFlags {
    static let premiumEnabled = false
    /// Public catalog reads are restricted to moderated Hong Kong records in
    /// Firestore. There is no bundled production catalog fallback.
    static let catalogEnabled = true
}

struct ProfileTab: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var authViewModel = AuthViewModel.shared
    @ObservedObject private var admin = AdminViewModel.shared
    @ObservedObject private var favorites = ClinicFavoritesStore.shared
    @ObservedObject private var catalogFavorites = CatalogFavoritesStore.shared
    @State private var showLogin = false
    @State private var showSignOutAlert = false
    @State private var showOfflineContacts = false

    var body: some View {
        NavigationStack {
            Group {
                switch authViewModel.authState {
                case .loading:
                    loadingView
                case .signedOut:
                    signedOutView
                case .signedIn:
                    signedInView
                }
            }
            .navigationTitle("我的")
            .organicBackground()
        }
        .fullScreenCover(isPresented: $showLogin) {
            LoginView(authViewModel: authViewModel)
        }
        .sheet(isPresented: $showOfflineContacts) {
            EmergencyContactsView()
        }
        .onChange(of: authViewModel.authState) { _, newState in
            if newState == .signedIn {
                showLogin = false
                Task {
                    await favorites.refresh(force: true)
                    await catalogFavorites.refresh(force: true)
                }
            } else if newState == .signedOut {
                favorites.clearLocalSession()
                catalogFavorites.clearLocalSession()
            }
            admin.refresh(uid: authViewModel.user?.uid)
        }
        .onAppear {
            admin.refresh(uid: authViewModel.user?.uid)
            if authViewModel.authState == .signedIn {
                Task {
                    await favorites.refresh()
                    await catalogFavorites.refresh()
                }
            }
        }
    }

    // MARK: - Loading

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.2)
            Text("載入中…")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Signed Out

    private var signedOutView: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(AppTheme.primary.opacity(colorScheme == .dark ? 0.24 : 0.12))
                            .frame(width: 72, height: 72)

                        Circle()
                            .stroke((colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary).opacity(0.32), lineWidth: 1.25)
                            .frame(width: 72, height: 72)

                        Image(systemName: "pawprint.fill")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                    }
                    .accessibilityHidden(true)

                    VStack(spacing: 6) {
                        Text("登入以解鎖完整功能")
                            .font(.title3.weight(.bold))

                        Text("收藏診所同服務、投稿評論、分享報價")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        Haptics.light()
                        showLogin = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "person.fill")
                            Text("登入 / 註冊")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .foregroundStyle(.white)
                        .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                    }
                    .buttonStyle(.appCard)
                    .accessibilityLabel("登入或註冊")
                    .accessibilityHint("開啟登入頁面")
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(
                    LinearGradient(
                        colors: [AppTheme.primary.opacity(0.08), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                )
                .appCard()

                VStack(spacing: 0) {
                    Button {
                        Haptics.light()
                        showOfflineContacts = true
                    } label: {
                        signedOutMenuRow("離線診所聯絡卡", systemImage: "phone.arrow.up.right")
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 48)

                    NavigationLink {
                        SupportContactView()
                    } label: {
                        signedOutMenuRow("支援與聯絡", systemImage: "questionmark.circle")
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 48)

                    NavigationLink {
                        SupportDeveloperView()
                    } label: {
                        signedOutMenuRow("支持開發", systemImage: "cup.and.saucer.fill")
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 48)

                    NavigationLink {
                        AboutVetMapView()
                    } label: {
                        signedOutMenuRow("關於 VetMap", systemImage: "info.circle")
                    }
                    .buttonStyle(.plain)
                }
                .appCard()
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .organicBackground()
    }

    private func signedOutMenuRow(_ title: LocalizedStringKey, systemImage: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)

            Spacer()

            Image(systemName: "chevron.forward")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }

    // MARK: - Signed In

    private var signedInView: some View {
        List {
            Section {
                userHeader
            }

            Section("我的毛孩與投稿") {
                NavigationLink {
                    PetCareHomeView()
                } label: {
                    Label("寵物照顧", systemImage: "pawprint.fill")
                }
                NavigationLink {
                    MyContributionsView()
                } label: {
                    Label("我的投稿與更正", systemImage: "text.badge.checkmark")
                }
                Button {
                    Haptics.light()
                    showOfflineContacts = true
                } label: {
                    Label("離線診所聯絡卡", systemImage: "phone.arrow.up.right")
                }
            }

            Section("我的收藏") {
                NavigationLink {
                    ClinicFavoritesView()
                } label: {
                    Label {
                        HStack {
                            Text("收藏診所")
                            Spacer()
                            if !favorites.clinicIDs.isEmpty {
                                Text("\(favorites.clinicIDs.count)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                                    .contentTransition(.numericText())
                                    .appPop()
                            }
                        }
                        .appMotion(value: favorites.clinicIDs.count)
                    } icon: {
                        Image(systemName: "building.2.fill")
                    }
                }

                if FeatureFlags.catalogEnabled {
                    NavigationLink {
                        CatalogFavoritesView()
                    } label: {
                        Label {
                            HStack {
                                Text("收藏服務")
                                Spacer()
                                if !catalogFavorites.itemIDs.isEmpty {
                                    Text("\(catalogFavorites.itemIDs.count)")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                        .contentTransition(.numericText())
                                        .appPop()
                                }
                            }
                            .appMotion(value: catalogFavorites.itemIDs.count)
                        } icon: {
                            Image(systemName: "shippingbox.fill")
                        }
                    }
                }
            }

            if admin.isAdmin {
                Section("管理") {
                    NavigationLink {
                        AdminPortalView()
                    } label: {
                        Label {
                            HStack {
                                Text("管理後台")
                                if ModerationStore.shared.totalPendingCount > 0 {
                                    Spacer()
                                    Text("\(ModerationStore.shared.totalPendingCount)")
                                        .font(.caption.weight(.bold))
                                        .monospacedDigit()
                                        .contentTransition(.numericText())
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(AppTheme.warning, in: Capsule())
                                        .appPop()
                                }
                            }
                            .appSnappyMotion(value: ModerationStore.shared.totalPendingCount)
                        } icon: {
                            Image(systemName: "shield.lefthalf.filled")
                        }
                    }
                    .accessibilityLabel("管理後台")
                }
            }

            if FeatureFlags.premiumEnabled {
                Section("Premium 會員") {
                    NavigationLink {
                        PremiumView()
                    } label: {
                        Label("升級 Premium", systemImage: "crown.fill")
                    }
                    .accessibilityLabel("升級 Premium")
                    .accessibilityHint("查看 Premium 會員方案")

                    NavigationLink {
                        PremiumView()
                    } label: {
                        Label("訂閱管理", systemImage: "creditcard.fill")
                    }
                }
            }

            Section("支持 VetMap") {
                NavigationLink {
                    SupportDeveloperView()
                } label: {
                    Label("請開發團隊飲杯嘢", systemImage: "cup.and.saucer.fill")
                }
                .accessibilityHint("一次性支持 VetMap 資料核實及維護，並非訂閱")
            }

            Section("設定") {
                NavigationLink {
                    AccountSettingsView(authViewModel: authViewModel)
                } label: {
                    Label("帳號設定", systemImage: "gearshape.fill")
                }

                Link(destination: URL(string: "https://vetmap-app.web.app")!) {
                    Label("隱私政策", systemImage: "hand.raised.fill")
                }

                NavigationLink {
                    SupportContactView()
                } label: {
                    Label("支援與聯絡", systemImage: "questionmark.circle.fill")
                }

                NavigationLink {
                    AboutVetMapView()
                } label: {
                    Label("關於 VetMap", systemImage: "info.circle.fill")
                }
            }

            #if DEBUG
            Section("開發者") {
                Toggle(isOn: $admin.debugAdminOverride) {
                    Label("模擬管理員身分", systemImage: "hammer.fill")
                }
                .tint(AppTheme.primary)
            }
            #endif

            Section {
                Button(role: .destructive) {
                    Haptics.warning()
                    showSignOutAlert = true
                } label: {
                    HStack {
                        Spacer()
                        Label("登出", systemImage: "rectangle.portrait.and.arrow.right")
                            .fontWeight(.medium)
                        Spacer()
                    }
                }
                .accessibilityLabel("登出")
                .accessibilityHint("登出目前帳戶")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .organicBackground()
        .alert("確認登出", isPresented: $showSignOutAlert) {
            Button("取消", role: .cancel) {}
            Button("登出", role: .destructive) {
                Haptics.medium()
                authViewModel.signOut()
            }
        } message: {
            Text("確定要登出嗎？")
        }
    }

    // MARK: - User Header

    private var userHeader: some View {
        HStack(spacing: 14) {
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 52))
                .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                .frame(width: 60, height: 60)

            VStack(alignment: .leading, spacing: 4) {
                Text(authViewModel.user?.displayName ?? "用戶")
                    .font(.headline)
                Text(authViewModel.user?.email ?? "")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.vertical, 8)
        .accessibilityLabel("用戶資料")
    }
}

private struct ClinicFavoritesView: View {
    @ObservedObject private var favorites = ClinicFavoritesStore.shared
    @State private var clinicsViewModel = ClinicsViewModel()

    private var favoriteClinics: [VetClinic] {
        let clinicsByID = Dictionary(
            uniqueKeysWithValues: clinicsViewModel.filteredClinics.map { ($0.id, $0) }
        )
        return favorites.clinicIDs.compactMap { clinicsByID[$0] }
    }

    private var unavailableFavoriteCount: Int {
        max(0, favorites.clinicIDs.count - favoriteClinics.count)
    }

    var body: some View {
        List {
            if let errorMessage = favorites.errorMessage {
                Section {
                    Label(errorMessage, systemImage: "icloud.slash")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.warning)

                    Button("重新同步") {
                        Task { await refresh() }
                    }
                }
            }

            if let networkError = clinicsViewModel.networkError {
                Section {
                    Label(networkError, systemImage: "wifi.slash")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.warning)

                    Button("重新載入診所") {
                        Task { await clinicsViewModel.retryLoad() }
                    }
                }
            }

            if favoriteClinics.isEmpty {
                Section {
                    if favorites.isLoading || clinicsViewModel.isLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("正在同步收藏…")
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, minHeight: 88)
                    } else {
                        ContentUnavailableView {
                            Label("尚未收藏診所", systemImage: "heart")
                        } description: {
                            Text("在診所詳情按心形按鈕，收藏會同步到你的 VetMap 帳戶。")
                        }
                        .frame(maxWidth: .infinity, minHeight: 220)
                    }
                }
            } else {
                Section {
                    ForEach(favoriteClinics) { clinic in
                        NavigationLink {
                            ClinicDetailView(clinic: clinic)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(clinic.name)
                                    .font(.headline)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(clinic.address)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                ClinicAvailabilityBadge(clinic: clinic, compact: true)
                            }
                            .padding(.vertical, 5)
                        }
                        .accessibilityHint("開啟收藏診所詳情")
                    }
                    .onDelete(perform: removeFavorites)
                } header: {
                    Text("\(favoriteClinics.count) 間診所")
                } footer: {
                    Text("按右上角「編輯」可移除收藏；變更會同步到你的帳戶。")
                }
            }

            if unavailableFavoriteCount > 0,
               !clinicsViewModel.isLoading,
               clinicsViewModel.networkError == nil {
                Section {
                    Label(
                        "另有 \(unavailableFavoriteCount) 項收藏目前未在公開診所目錄顯示。",
                        systemImage: "eye.slash"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .organicBackground()
        .navigationTitle("收藏診所")
        .toolbar {
            if !favoriteClinics.isEmpty {
                EditButton()
            }
        }
        .refreshable { await refresh() }
        .task { await refresh() }
    }

    private func refresh() async {
        await favorites.refresh(force: true)
        await clinicsViewModel.retryLoad()
    }

    private func removeFavorites(at offsets: IndexSet) {
        Haptics.medium()
        let clinicIDs = offsets.compactMap { index in
            favoriteClinics.indices.contains(index) ? favoriteClinics[index].id : nil
        }
        Task {
            for clinicID in clinicIDs {
                await favorites.setFavorite(clinicID, isFavorite: false)
            }
        }
    }
}

private struct CatalogFavoritesView: View {
    @ObservedObject private var favorites = CatalogFavoritesStore.shared
    @State private var productViewModel = ProductViewModel()
    @State private var insuranceViewModel = InsuranceViewModel()
    @State private var showRemoveUnavailableAlert = false

    private var savedServices: [PetProduct] {
        let productsByID = Dictionary(
            uniqueKeysWithValues: productViewModel.products.map { ($0.id, $0) }
        )
        return favorites.itemIDs.compactMap { productsByID[$0] }
    }

    private var savedInsurancePlans: [Insurance] {
        let plansByID = Dictionary(
            uniqueKeysWithValues: insuranceViewModel.plans.map { ($0.id, $0) }
        )
        return favorites.itemIDs.compactMap { plansByID[$0] }
    }

    private var visibleItemIDs: Set<String> {
        Set(savedServices.map(\.id) + savedInsurancePlans.map(\.id))
    }

    private var unavailableItemIDs: [String] {
        favorites.itemIDs.filter { !visibleItemIDs.contains($0) }
    }

    private var isLoading: Bool {
        favorites.isLoading
            || productViewModel.isLoading
            || insuranceViewModel.isLoading
    }

    private var catalogLoadFailed: Bool {
        productViewModel.errorMessage != nil || insuranceViewModel.errorMessage != nil
    }

    private var hasVisibleItems: Bool {
        !savedServices.isEmpty || !savedInsurancePlans.isEmpty
    }

    var body: some View {
        List {
            synchronizationErrors

            if savedServices.isEmpty && savedInsurancePlans.isEmpty {
                Section {
                    emptyOrLoadingState
                }
            }

            if !savedServices.isEmpty {
                Section("寵物服務（\(savedServices.count)）") {
                    ForEach(savedServices) { product in
                        NavigationLink {
                            ProductDetailView(product: product)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(product.name)
                                    .font(.headline)
                                    .fixedSize(horizontal: false, vertical: true)
                                Text(product.category)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 5)
                        }
                        .accessibilityHint("開啟收藏服務詳情")
                    }
                    .onDelete(perform: removeServices)
                }
            }

            if !savedInsurancePlans.isEmpty {
                Section("保險官方入口（\(savedInsurancePlans.count)）") {
                    ForEach(savedInsurancePlans) { plan in
                        NavigationLink {
                            InsuranceDetailView(
                                plan: plan,
                                viewModel: insuranceViewModel
                            )
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(plan.providerName)
                                    .font(.headline)
                                Text(plan.planName)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 5)
                        }
                        .accessibilityHint("開啟收藏保險入口詳情")
                    }
                    .onDelete(perform: removeInsurancePlans)
                }
            }

            if !unavailableItemIDs.isEmpty,
               !isLoading,
               !catalogLoadFailed {
                Section {
                    Label(
                        "另有 \(unavailableItemIDs.count) 項收藏目前未在公開目錄顯示。",
                        systemImage: "eye.slash"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                    Button("移除無法顯示的收藏", role: .destructive) {
                        Haptics.warning()
                        showRemoveUnavailableAlert = true
                    }
                } footer: {
                    Text("目錄項目可能因資料到期、下架或識別碼更新而暫時不可用。")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("收藏服務")
        .toolbar {
            if hasVisibleItems {
                EditButton()
            }
        }
        .confirmationDialog(
            "確定要移除 \(unavailableItemIDs.count) 項目前無法顯示的收藏嗎？",
            isPresented: $showRemoveUnavailableAlert,
            titleVisibility: .visible
        ) {
            Button("移除收藏", role: .destructive) {
                Haptics.medium()
                removeUnavailableItems()
            }
            Button("取消", role: .cancel) {}
        }
        .refreshable { await refresh() }
        .task { await refresh() }
    }

    @ViewBuilder
    private var synchronizationErrors: some View {
        if let errorMessage = favorites.errorMessage {
            Section {
                Label(errorMessage, systemImage: "icloud.slash")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.warning)

                Button("重新同步") {
                    Task { await favorites.refresh(force: true) }
                }
            }
        }

        if let errorMessage = productViewModel.errorMessage {
            Section {
                Label(errorMessage, systemImage: "wifi.slash")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.warning)

                Button("重新載入服務") {
                    Task { await productViewModel.loadProducts() }
                }
            }
        }

        if let errorMessage = insuranceViewModel.errorMessage {
            Section {
                Label(errorMessage, systemImage: "wifi.slash")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.warning)

                Button("重新載入保險入口") {
                    Task { await insuranceViewModel.loadPlans() }
                }
            }
        }
    }

    @ViewBuilder
    private var emptyOrLoadingState: some View {
        if isLoading {
            HStack(spacing: 10) {
                ProgressView()
                Text("正在同步收藏服務…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
        } else if favorites.itemIDs.isEmpty {
            ContentUnavailableView {
                Label("尚未收藏服務", systemImage: "heart")
            } description: {
                Text("在服務或保險詳情按心形按鈕，收藏會同步到你的 VetMap 帳戶。")
            }
            .frame(maxWidth: .infinity, minHeight: 220)
        } else if catalogLoadFailed {
            ContentUnavailableView {
                Label("未能顯示收藏", systemImage: "wifi.exclamationmark")
            } description: {
                Text("請使用上方重試按鈕重新載入香港服務及保險目錄。")
            }
            .frame(maxWidth: .infinity, minHeight: 180)
        }
    }

    private func refresh() async {
        await favorites.refresh(force: true)
        await productViewModel.loadProducts()
        await insuranceViewModel.loadPlans()
    }

    private func removeServices(at offsets: IndexSet) {
        remove(offsets: offsets, from: savedServices)
    }

    private func removeInsurancePlans(at offsets: IndexSet) {
        remove(offsets: offsets, from: savedInsurancePlans)
    }

    private func remove<Item: Identifiable>(
        offsets: IndexSet,
        from items: [Item]
    ) where Item.ID == String {
        Haptics.medium()
        let itemIDs = offsets.compactMap { index in
            items.indices.contains(index) ? items[index].id : nil
        }
        Task {
            for itemID in itemIDs {
                await favorites.setSaved(itemID, isSaved: false)
            }
        }
    }

    private func removeUnavailableItems() {
        let itemIDs = unavailableItemIDs
        Task {
            for itemID in itemIDs {
                await favorites.setSaved(itemID, isSaved: false)
            }
        }
    }
}

private struct SupportContactView: View {
    private let supportURL = URL(string: "https://vetmap-app.web.app/support")!
    private let supportEmail = "vetmap.app@gmail.com"
    private let supportEmailURL = URL(string: "mailto:vetmap.app@gmail.com")!
    @State private var copiedEmail = false

    var body: some View {
        List {
            Section("取得協助") {
                Text("查看常見問題、帳戶支援及私隱資料要求的處理方法。")

                Link(destination: supportURL) {
                    Label("開啟 VetMap 支援網頁", systemImage: "safari")
                }
                .accessibilityHint("在瀏覽器開啟 VetMap 支援網頁")
            }

            Section("聯絡 VetMap") {
                HStack {
                    Text("vetmap.app@gmail.com")
                        .textSelection(.enabled)
                    Spacer()
                    Button {
                        UIPasteboard.general.string = supportEmail
                        Haptics.success()
                        copiedEmail = true
                    } label: {
                        Label(
                            copiedEmail ? "已複製" : "複製",
                            systemImage: copiedEmail ? "checkmark.circle.fill" : "doc.on.doc"
                        )
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(copiedEmail ? .green : AppTheme.primary)
                        .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.borderless)
                    .appSnappyMotion(value: copiedEmail)
                }

                Link(destination: supportEmailURL) {
                    Label("電郵支援", systemImage: "envelope.fill")
                }
                .accessibilityHint("建立寄給 VetMap 支援團隊的電郵")
            }

            Section("診所資料更正") {
                Text("如發現診所地址、電話或營運狀態有誤，可在診所詳情頁舉報，或提交更新資料供審核。")
            }
        }
        .navigationTitle("支援與聯絡")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AboutVetMapView: View {
    private let addressLookupURL = URL(
        string: "https://data.gov.hk/tc-data/dataset/hk-dpo-als_01-als"
    )!
    private let openDataTermsURL = URL(
        string: "https://data.gov.hk/tc/terms-and-conditions"
    )!

    var body: some View {
        List {
            Section("VetMap") {
                Text("香港寵物醫療及服務目錄，讓用戶搜尋診所、投稿資料、分享評價及報價。")
            }

            Section("診所資料") {
                Text("診所目錄由 VetMap 建立或經授權使用，並由 VetMap 整理及審核。資料可能隨時間變更，求診前請直接向診所確認。")

                Text("部分地址座標資料來源為香港特別行政區政府數字政策辦公室「地址搜尋服務」。相關資料的知識產權由香港特別行政區政府及有關機構擁有。VetMap 的使用不代表政府認可本 App。")

                Link(destination: addressLookupURL) {
                    Label("地址搜尋服務", systemImage: "map")
                }

                Link(destination: openDataTermsURL) {
                    Label("開放數據使用條款", systemImage: "doc.text")
                }
            }

            Section("更正資料") {
                Text("如發現診所地址、電話或營運狀態有誤，可在診所詳情頁舉報，或提交更新資料供審核。")
            }
        }
        .navigationTitle("關於 VetMap")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    ProfileTab()
}
