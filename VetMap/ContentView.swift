import Observation
import SwiftUI
import UIKit

@Observable
@MainActor
final class TabBarCollapseController {
    private(set) var isCollapsed = false

    func handleScroll(oldY: CGFloat, newY: CGFloat) {
        if newY < 24 {
            if isCollapsed { isCollapsed = false }
            return
        }
        let delta = newY - oldY
        if newY > 48 && delta > 14 {
            if !isCollapsed { isCollapsed = true }
        } else if delta < -10 {
            if isCollapsed { isCollapsed = false }
        }
    }

    func expand() {
        if isCollapsed { isCollapsed = false }
    }
}

struct ContentView: View {
    private static let configureAppearanceOnce: Void = {
        AppChromeAppearance.configure()
    }()

    init() {
        _ = Self.configureAppearanceOnce
    }

    @StateObject private var authViewModel = AuthViewModel.shared
    @State private var networkMonitor = NetworkMonitor()
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedTab: SidebarTab? = AppLaunchFlags.initialTab
    @State private var phoneTab: SidebarTab = AppLaunchFlags.initialTab
    @State private var tabBarController = TabBarCollapseController()
    @State private var shortcutMenuTab: SidebarTab?
    @State private var showShortcutEmergencyContacts = false
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false

    enum SidebarTab: String, CaseIterable {
        case home = "首頁"
        case clinics = "診所"
        case products = "服務"
        case messages = "訊息"
        case profile = "我的"

        var systemImage: String {
            switch self {
            case .home: "map.fill"
            case .clinics: "cross.case.fill"
            case .products: "storefront.fill"
            case .messages: "bubble.left.and.bubble.right.fill"
            case .profile: "person.fill"
            }
        }
    }

    private static var visibleTabs: [SidebarTab] {
        SidebarTab.allCases.filter { tab in
            tab != .products || FeatureFlags.catalogEnabled
        }
    }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                ipadLayout
            } else {
                iphoneLayout
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if !networkMonitor.isConnected {
                HStack(spacing: 6) {
                    Image(systemName: "wifi.slash")
                        .font(.caption.weight(.semibold))
                    Text("目前離線 · 顯示上次已載入資料")
                        .font(.caption.weight(.medium))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(AppTheme.warning, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
                .padding(.top, 4)
                .padding(.bottom, 2)
                .transition(AppMotion.topBannerTransition(reduceMotion: reduceMotion))
                .accessibilityElement(children: .combine)
                .accessibilityLabel("目前離線，顯示上次已載入資料")
            }
        }
        .appMotion(value: networkMonitor.isConnected)
        .environmentObject(authViewModel)
        .fullScreenCover(isPresented: Binding(
            get: { !hasSeenOnboarding },
            set: { if !$0 { hasSeenOnboarding = true } }
        )) {
            OnboardingView()
        }
        .environment(\.appMotionReduceOverride, AppLaunchFlags.forceReducedMotion)
        .environment(\.dynamicTypeSize, AppLaunchFlags.forceAccessibilityText ? .accessibility5 : dynamicTypeSize)
        .onAppear {
            // 只在已過 onboarding 時評估顯示評分提示。
            if hasSeenOnboarding {
                triggerRatingPromptIfNeeded()
            }
        }
        .onChange(of: hasSeenOnboarding) { _, seen in
            // Onboarding 完成後才評估顯示評分提示。
            if seen {
                triggerRatingPromptIfNeeded()
            }
        }
    }

    @State private var didTriggerRatingPrompt = false

    private func triggerRatingPromptIfNeeded() {
        guard !didTriggerRatingPrompt else { return }
        guard !AppLaunchFlags.isScreenshotMode else { return }
        didTriggerRatingPrompt = true
        RatingPrompt.requestReviewIfAppropriate()
    }

    private var iphoneLayout: some View {
        TabView(selection: $phoneTab) {
            HomeTab()
                .background(NativeTabBarHider())
                .toolbar(.hidden, for: .tabBar)
                .tabItem {
                    Label("首頁", systemImage: "map.fill")
                }
                .tag(SidebarTab.home)
                .accessibilityLabel("首頁")

            ClinicsTab()
                .background(NativeTabBarHider())
                .toolbar(.hidden, for: .tabBar)
                .tabItem {
                    Label("診所", systemImage: "cross.case.fill")
                }
                .tag(SidebarTab.clinics)
                .accessibilityLabel("診所")

            if FeatureFlags.catalogEnabled {
                ProductsTab()
                    .background(NativeTabBarHider())
                    .toolbar(.hidden, for: .tabBar)
                    .tabItem {
                        Label("服務", systemImage: "storefront.fill")
                    }
                    .tag(SidebarTab.products)
                    .accessibilityLabel("寵物服務及保險")
            }

            ChatListView()
                .background(NativeTabBarHider())
                .toolbar(.hidden, for: .tabBar)
                .tabItem {
                    Label("訊息", systemImage: "bubble.left.and.bubble.right.fill")
                }
                .tag(SidebarTab.messages)
                .accessibilityLabel("訊息")

            ProfileTab()
                .background(NativeTabBarHider())
                .toolbar(.hidden, for: .tabBar)
                .tabItem {
                    Label("我的", systemImage: "person.fill")
                }
                .tag(SidebarTab.profile)
                .accessibilityLabel("我的")
        }
        .tint(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
        .environment(tabBarController)
        .onChange(of: phoneTab) { _, _ in
            tabBarController.expand()
        }
        .overlay(alignment: .bottom) {
            VetMapFloatingTabBar(
                selectedTab: $phoneTab,
                tabs: Self.visibleTabs,
                controller: tabBarController,
                shortcutMenuTab: $shortcutMenuTab,
                onOpenOfflineContacts: {
                    showShortcutEmergencyContacts = true
                }
            )
        }
        .overlay {
            if let menuTab = shortcutMenuTab {
                VetMapTabShortcutOverlay(
                    tab: menuTab,
                    onSelectTab: { target in
                        withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                            phoneTab = target
                            shortcutMenuTab = nil
                        }
                        tabBarController.expand()
                    },
                    onOpenOfflineContacts: {
                        withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                            shortcutMenuTab = nil
                        }
                        showShortcutEmergencyContacts = true
                    },
                    onDismiss: {
                        withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                            shortcutMenuTab = nil
                        }
                    }
                )
                .transition(AppMotion.transition(reduceMotion: reduceMotion))
            }
        }
        .sheet(isPresented: $showShortcutEmergencyContacts) {
            EmergencyContactsView()
        }
    }

    private var ipadLayout: some View {
        NavigationSplitView {
            List(selection: $selectedTab) {
                ForEach(Self.visibleTabs, id: \.self) { tab in
                    Label(tab.rawValue, systemImage: tab.systemImage)
                        .tag(tab)
                }
            }
            .navigationTitle("VetMap")
            .listStyle(.sidebar)
        } detail: {
            Group {
                if let selectedTab {
                    switch selectedTab {
                    case .home:
                        HomeTab()
                    case .clinics:
                        ClinicsTab()
                    case .products:
                        ProductsTab()
                    case .messages:
                        ChatListView()
                    case .profile:
                        ProfileTab()
                    }
                } else {
                    ContentUnavailableView(
                        "選擇分頁",
                        systemImage: "sidebar.left",
                        description: Text("從側邊欄選擇一個分頁")
                    )
                }
            }
        }
    }
}

#Preview {
    ContentView()
}

/// 截圖模式（傳入 `-UITestSuppressPrompts`）：抑制系統權限／評分彈窗，
/// 令 ASO 自動截圖唔會俾對話框蓋住。
/// `-screenshotScreen <id>` 直接開指定畫面，俾 simctl 逐張截圖（毋須 UITest target）。
enum AppLaunchFlags {
    static let isScreenshotMode = ProcessInfo.processInfo.arguments.contains("-UITestSuppressPrompts")

    // Cloud UI tests exercise real SwiftUI accessibility behavior without changing
    // the device's persistent settings. These overrides do not exist in Release.
    static var forceReducedMotion: Bool {
        #if DEBUG
        isScreenshotMode && ProcessInfo.processInfo.arguments.contains("-UITestReduceMotion")
        #else
        false
        #endif
    }

    static var forceAccessibilityText: Bool {
        #if DEBUG
        isScreenshotMode && ProcessInfo.processInfo.arguments.contains("-UITestAccessibilityText")
        #else
        false
        #endif
    }

    static var screenshotScreen: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screenshotScreen"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static var initialTab: ContentView.SidebarTab {
        switch screenshotScreen {
        case "02-Clinics", "03-ClinicDetail": .clinics
        case "04-Community": .clinics
        case "04-Products": .products
        case "05-Messages": .messages
        case "05-Profile": .profile
        default: .home
        }
    }

    static var autoPresentClinic: Bool { screenshotScreen == "03-ClinicDetail" }
}

enum AppChromeAppearance {
    static func configure() {
        let warmBase = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 1.0)
                : UIColor(red: 0.98, green: 0.96, blue: 0.93, alpha: 1.0)
        }
        let warmTranslucent = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(red: 0.10, green: 0.09, blue: 0.08, alpha: 0.92)
                : UIColor(red: 0.98, green: 0.96, blue: 0.93, alpha: 0.94)
        }
        let hairline = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.10)
                : UIColor(red: 0.36, green: 0.27, blue: 0.18, alpha: 0.12)
        }

        let navScrollEdge = UINavigationBarAppearance()
        navScrollEdge.configureWithOpaqueBackground()
        navScrollEdge.backgroundColor = warmBase
        navScrollEdge.shadowColor = .clear

        let navStandard = UINavigationBarAppearance()
        navStandard.configureWithDefaultBackground()
        navStandard.backgroundColor = warmTranslucent
        navStandard.shadowColor = hairline

        let navBar = UINavigationBar.appearance()
        navBar.scrollEdgeAppearance = navScrollEdge
        navBar.standardAppearance = navStandard
        navBar.compactAppearance = navStandard

        UITabBar.appearance().isHidden = true
    }
}

private struct NativeTabBarHider: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> HiderViewController {
        HiderViewController()
    }

    func updateUIViewController(_ uiViewController: HiderViewController, context: Context) {
        uiViewController.hideTabBar()
    }

    final class HiderViewController: UIViewController {
        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = .clear
            view.isUserInteractionEnabled = false
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            hideTabBar()
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            hideTabBar()
        }

        func hideTabBar() {
            var current: UIViewController? = self
            while let vc = current {
                if let tabBar = vc.tabBarController?.tabBar {
                    if !tabBar.isHidden { tabBar.isHidden = true }
                    if tabBar.alpha != 0 { tabBar.alpha = 0 }
                }
                current = vc.parent
            }
        }
    }
}

enum AppTheme {
    // Dark amber maintains readable white text for prominent controls while
    // retaining green exclusively for semantic open-status indicators.
    static let primary = Color(red: 0.64, green: 0.31, blue: 0.02)
    static let accent = Color(red: 0.29, green: 0.43, blue: 0.48)
    static let warning = Color(red: 0.74, green: 0.33, blue: 0.04)
    static let primaryDarkText = Color(red: 1.0, green: 0.78, blue: 0.42)
    static let accentDarkText = Color(red: 0.62, green: 0.80, blue: 0.86)
    static let screenBackground = Color(.systemGroupedBackground)
    static let surface = Color(.secondarySystemGroupedBackground)
    static let cardRadius: CGFloat = 12
    static let compactRadius: CGFloat = 8
    static let hairline = Color(.separator).opacity(0.15)

    static func cardFill(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.16, green: 0.145, blue: 0.135)
            : Color(.systemBackground)
    }

    static func nestedSurface(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color.white.opacity(0.065)
            : surface
    }

    static func chipForeground(for tint: Color, colorScheme: ColorScheme) -> Color {
        guard colorScheme == .dark else { return tint }
        if tint == primary { return primaryDarkText }
        if tint == accent { return accentDarkText }
        if tint == warning { return primaryDarkText }
        return Color.white.opacity(0.92)
    }
}

struct AppCardModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var fill: Color? = nil
    var stroke: Color = AppTheme.hairline

    func body(content: Content) -> some View {
        let resolvedFill = fill ?? AppTheme.cardFill(for: colorScheme)
        let borderColors: [Color] = colorScheme == .dark
            ? [Color.white.opacity(0.14), stroke]
            : [Color.white.opacity(0.85), stroke]

        content
            .background(resolvedFill, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: borderColors,
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: .black.opacity(colorScheme == .dark ? 0.24 : 0.045),
                radius: 8,
                y: 3
            )
    }
}

struct AppChipModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color = AppTheme.primary
    var isFilled = false

    func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        let foreground = isFilled ? Color.white : AppTheme.chipForeground(for: tint, colorScheme: colorScheme)
        let background = isFilled ? tint : tint.opacity(isDark ? 0.26 : 0.11)
        let strokeColor = isFilled ? Color.clear : (isDark ? foreground.opacity(0.32) : Color.clear)

        content
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                background,
                in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                    .stroke(strokeColor, lineWidth: isDark && !isFilled ? 0.75 : 0)
            )
    }
}

extension View {
    func appCard(fill: Color? = nil, stroke: Color = AppTheme.hairline) -> some View {
        modifier(AppCardModifier(fill: fill, stroke: stroke))
    }

    func appChip(tint: Color = AppTheme.primary, isFilled: Bool = false) -> some View {
        modifier(AppChipModifier(tint: tint, isFilled: isFilled))
    }

    @ViewBuilder
    func trackFloatingTabBarScroll(_ controller: TabBarCollapseController?) -> some View {
        if #available(iOS 18.0, *), let controller {
            self.onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { oldY, newY in
                controller.handleScroll(oldY: oldY, newY: newY)
            }
        } else {
            self
        }
    }
}

// MARK: - Floating Menu Bar (Reel-inspired: Capsule + Sliding Pill + Scrub + Bounce + Shrink + Shortcuts)

private struct VetMapFloatingTabBar: View {
    @Binding var selectedTab: ContentView.SidebarTab
    let tabs: [ContentView.SidebarTab]
    let controller: TabBarCollapseController
    @Binding var shortcutMenuTab: ContentView.SidebarTab?
    let onOpenOfflineContacts: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appReduceMotion) private var reduceMotion
    @Namespace private var tabNamespace
    @State private var scrubbedTab: ContentView.SidebarTab?
    @State private var barWidth: CGFloat = 0
    @State private var bounceCounts: [ContentView.SidebarTab: Int] = [:]
    @State private var suppressTap = false

    private var activeTab: ContentView.SidebarTab {
        scrubbedTab ?? selectedTab
    }

    private var isDark: Bool {
        colorScheme == .dark
    }

    private var capsuleFill: Color {
        isDark
            ? Color(red: 0.14, green: 0.13, blue: 0.12).opacity(0.88)
            : Color(red: 0.99, green: 0.97, blue: 0.94).opacity(0.88)
    }

    private var activePillFill: Color {
        isDark
            ? AppTheme.primary
            : Color(red: 0.22, green: 0.16, blue: 0.11)
    }

    private var borderGradient: LinearGradient {
        LinearGradient(
            colors: isDark
                ? [Color.white.opacity(0.20), Color.white.opacity(0.08)]
                : [Color.white.opacity(0.92), Color(red: 0.36, green: 0.27, blue: 0.18).opacity(0.14)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var body: some View {
        Group {
            if controller.isCollapsed {
                collapsedBar
                    .transition(AppMotion.scalePop(reduceMotion: reduceMotion))
            } else {
                expandedBar
                    .transition(AppMotion.scalePop(reduceMotion: reduceMotion))
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 6)
        .animation(AppMotion.fluid(reduceMotion: reduceMotion), value: controller.isCollapsed)
        .animation(AppMotion.snappy(reduceMotion: reduceMotion), value: activeTab)
    }

    private var collapsedBar: some View {
        HStack {
            Button {
                Haptics.light()
                withAnimation(AppMotion.fluid(reduceMotion: reduceMotion)) {
                    controller.expand()
                }
            } label: {
                Image(systemName: selectedTab.systemImage)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(isDark ? AppTheme.primaryDarkText : Color(red: 0.22, green: 0.16, blue: 0.11))
                    .frame(width: 48, height: 48)
                    .background(.ultraThinMaterial, in: Circle())
                    .background(capsuleFill, in: Circle())
                    .overlay(Circle().stroke(borderGradient, lineWidth: 1))
                    .shadow(color: .black.opacity(isDark ? 0.34 : 0.12), radius: 12, y: 5)
                    .shadow(color: .black.opacity(0.05), radius: 2, y: 1)
            }
            .buttonStyle(.appCard)
            .accessibilityLabel("展開導航列，目前分頁\(selectedTab.rawValue)")

            Spacer()

            Button {
                Haptics.light()
                onOpenOfflineContacts()
            } label: {
                Image(systemName: "phone.badge.waveform")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isDark ? AppTheme.primaryDarkText : AppTheme.primary)
                    .frame(width: 48, height: 48)
                    .background(.ultraThinMaterial, in: Circle())
                    .background(capsuleFill, in: Circle())
                    .overlay(Circle().stroke(borderGradient, lineWidth: 1))
                    .shadow(color: .black.opacity(isDark ? 0.34 : 0.12), radius: 12, y: 5)
                    .shadow(color: .black.opacity(0.05), radius: 2, y: 1)
            }
            .buttonStyle(.appCard)
            .accessibilityLabel("離線診所聯絡卡")
        }
    }

    private var expandedBar: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.self) { tab in
                tabItemButton(for: tab)
            }
        }
        .padding(4)
        .frame(height: 60)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { barWidth = proxy.size.width }
                    .onChange(of: proxy.size.width) { _, width in
                        barWidth = width
                    }
            }
        }
        .background(.ultraThinMaterial, in: Capsule())
        .background(capsuleFill, in: Capsule())
        .overlay(Capsule().stroke(borderGradient, lineWidth: 1))
        .shadow(color: .black.opacity(isDark ? 0.36 : 0.10), radius: 14, y: 6)
        .shadow(color: .black.opacity(isDark ? 0.18 : 0.04), radius: 3, y: 1)
        .gesture(scrubGesture)
    }

    private func tabItemButton(for tab: ContentView.SidebarTab) -> some View {
        let isActive = activeTab == tab
        let inactiveColor = isDark ? Color.white.opacity(0.62) : Color(red: 0.43, green: 0.39, blue: 0.35)
        let bounceValue = reduceMotion ? 0 : (bounceCounts[tab] ?? 0)

        return Button {
            if suppressTap {
                suppressTap = false
                return
            }
            select(tab)
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.systemImage)
                    .font(.system(size: 18, weight: isActive ? .semibold : .medium))
                    .symbolEffect(.bounce, value: bounceValue)
                Text(tab.rawValue)
                    .font(.system(size: 10, weight: isActive ? .semibold : .medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isActive ? Color.white : inactiveColor)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                if isActive {
                    Capsule()
                        .fill(activePillFill)
                        .matchedGeometryEffect(id: "activeTabPill", in: tabNamespace)
                        .shadow(color: activePillFill.opacity(isDark ? 0.35 : 0.22), radius: 6, y: 2)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.42).onEnded { _ in
                guard scrubbedTab == nil else { return }
                suppressTap = true
                Haptics.medium()
                withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                    shortcutMenuTab = tab
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    suppressTap = false
                }
            }
        )
        .accessibilityLabel(tab.rawValue)
        .accessibilityAddTraits(selectedTab == tab ? [.isSelected] : [])
        .accessibilityHint("點按切換分頁，長按顯示快捷入口")
    }

    private var scrubGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                guard barWidth > 0, !tabs.isEmpty else { return }
                let segmentWidth = barWidth / CGFloat(tabs.count)
                let rawIndex = Int(value.location.x / segmentWidth)
                let clamped = min(max(rawIndex, 0), tabs.count - 1)
                let hovered = tabs[clamped]
                if hovered != activeTab {
                    Haptics.selection()
                    withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                        scrubbedTab = hovered
                    }
                } else if scrubbedTab == nil {
                    scrubbedTab = hovered
                }
            }
            .onEnded { _ in
                if let target = scrubbedTab {
                    scrubbedTab = nil
                    select(target, playHaptic: target != selectedTab)
                }
            }
    }

    private func select(_ tab: ContentView.SidebarTab, playHaptic: Bool = true) {
        if playHaptic {
            Haptics.selection()
        }
        withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
            selectedTab = tab
            controller.expand()
        }
        bounceCounts[tab, default: 0] += 1
    }
}

private struct VetMapTabShortcutOverlay: View {
    let tab: ContentView.SidebarTab
    let onSelectTab: (ContentView.SidebarTab) -> Void
    let onOpenOfflineContacts: () -> Void
    let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    private var accentTint: Color {
        colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(colorScheme == .dark ? 0.42 : 0.18)
                .ignoresSafeArea()
                .onTapGesture(perform: onDismiss)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("\(tab.rawValue) 快捷入口", systemImage: tab.systemImage)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(accentTint)
                    Spacer()
                    Button {
                        Haptics.light()
                        onDismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("關閉快捷選單")
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 4)

                shortcutRow(title: "附近獸醫地圖", subtitle: "搜尋 24 小時及營業中診所", systemImage: "map.fill") {
                    onSelectTab(.home)
                }
                shortcutRow(title: "瀏覽診所目錄", subtitle: "比較及查看全部已審核診所", systemImage: "cross.case.fill") {
                    onSelectTab(.clinics)
                }
                if FeatureFlags.catalogEnabled {
                    shortcutRow(title: "寵物服務及保險", subtitle: "瀏覽美容、用品、善終及保險", systemImage: "storefront.fill") {
                        onSelectTab(.products)
                    }
                }
                shortcutRow(title: "離線診所聯絡卡", subtitle: "無網絡都可即時致電診所", systemImage: "phone.badge.waveform") {
                    onOpenOfflineContacts()
                }
            }
            .padding(.bottom, 10)
            .frame(maxWidth: 320)
            .appCard()
            .padding(.horizontal, 20)
            .padding(.bottom, 86)
        }
    }

    private func shortcutRow(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accentTint)
                    .frame(width: 34, height: 34)
                    .background(AppTheme.primary.opacity(colorScheme == .dark ? 0.24 : 0.11), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
