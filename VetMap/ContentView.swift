import SwiftUI

struct ContentView: View {
    @StateObject private var authViewModel = AuthViewModel.shared
    @State private var networkMonitor = NetworkMonitor()
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var selectedTab: SidebarTab? = AppLaunchFlags.initialTab
    @State private var phoneTab: SidebarTab = AppLaunchFlags.initialTab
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
        ZStack(alignment: .top) {
            if horizontalSizeClass == .regular {
                ipadLayout
            } else {
                iphoneLayout
            }

            VStack(spacing: 0) {
                if !networkMonitor.isConnected {
                    Label("離線模式 — 雲端資料可能未更新", systemImage: "wifi.slash")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(AppTheme.warning, in: Capsule())
                        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .appReveal(.banner)
                }
            }
            .appMotion(.arrive, value: networkMonitor.isConnected)
        }
        .environmentObject(authViewModel)
        .onOpenURL(perform: open)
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

    /// 小工具入口。
    private func open(_ url: URL) {
        guard let route = AppRoute(url) else { return }
        phoneTab = .home
        selectedTab = .home
        if route == .urgent { urgentRequested = true }
    }

    @State private var urgentRequested = AppLaunchFlags.screenshotScreen == "01-Urgent"
    @State private var didTriggerRatingPrompt = false

    private func triggerRatingPromptIfNeeded() {
        guard !didTriggerRatingPrompt else { return }
        guard !AppLaunchFlags.isScreenshotMode else { return }
        didTriggerRatingPrompt = true
        RatingPrompt.requestReviewIfAppropriate()
    }

    private var iphoneLayout: some View {
        TabView(selection: $phoneTab) {
            HomeTab(urgentRequested: $urgentRequested)
                .tabItem {
                    Label("首頁", systemImage: "map.fill")
                }
                .tag(SidebarTab.home)
                .accessibilityLabel("首頁")

            ClinicsTab()
                .tabItem {
                    Label("診所", systemImage: "cross.case.fill")
                }
                .tag(SidebarTab.clinics)
                .accessibilityLabel("診所")

            if FeatureFlags.catalogEnabled {
                ProductsTab()
                    .tabItem {
                        Label("服務", systemImage: "storefront.fill")
                    }
                    .tag(SidebarTab.products)
                    .accessibilityLabel("寵物服務及保險")
            }

            ChatListView()
                .tabItem {
                    Label("訊息", systemImage: "bubble.left.and.bubble.right.fill")
                }
                .tag(SidebarTab.messages)
                .accessibilityLabel("訊息")

            ProfileTab()
                .tabItem {
                    Label("我的", systemImage: "person.fill")
                }
                .tag(SidebarTab.profile)
                .accessibilityLabel("我的")
        }
        .tint(AppTheme.primaryInk)
    }

    private var ipadLayout: some View {
        NavigationSplitView {
            List(selection: $selectedTab) {
                ForEach(Self.visibleTabs, id: \.self) { tab in
                    Label(LocalizedStringKey(tab.rawValue), systemImage: tab.systemImage)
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
                        HomeTab(urgentRequested: $urgentRequested)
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
                    PetStateView(.searching, "選擇分頁") {
                        Text("從側邊欄選擇一個分頁")
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
}

/// 由小工具打開 app 嘅目的地；網址要同 `VetMapWidget` 一致。
enum AppRoute: String {
    case urgent
    case map

    init?(_ url: URL) {
        guard url.scheme == "vetmap", let host = url.host() else { return nil }
        self.init(rawValue: host)
    }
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

enum AppTheme {
    // Dark amber maintains readable white text for prominent controls while
    // retaining green exclusively for semantic open-status indicators.
    static let primary = Color(red: 0.64, green: 0.31, blue: 0.02)
    static let accent = Color(red: 0.29, green: 0.43, blue: 0.48)
    static let warning = Color(red: 0.74, green: 0.33, blue: 0.04)
    static let screenBackground = dynamic(light: (0.976, 0.961, 0.937), dark: (0.082, 0.075, 0.067))
    static let card = dynamic(light: (1, 1, 1), dark: (0.149, 0.137, 0.125))
    static let surface = dynamic(light: (0.961, 0.941, 0.910), dark: (0.196, 0.180, 0.165))
    static let skeleton = dynamic(light: (0.902, 0.875, 0.835), dark: (0.265, 0.247, 0.227))

    // Ink = 文字與 icon 用色。深色模式提亮，確保對比度達 4.5:1。
    static let primaryInk = dynamic(light: (0.64, 0.31, 0.02), dark: (0.973, 0.706, 0.396))
    static let accentInk = dynamic(light: (0.29, 0.43, 0.48), dark: (0.620, 0.784, 0.835))
    static let warningInk = dynamic(light: (0.698, 0.294, 0.027), dark: (1.0, 0.639, 0.361))
    /// 綠色只代表「而家營業中」。
    static let open = dynamic(light: (0.075, 0.455, 0.290), dark: (0.290, 0.690, 0.478))
    static let openInk = dynamic(light: (0.055, 0.400, 0.255), dark: (0.480, 0.860, 0.640))
    static let heart = dynamic(light: (0.827, 0.184, 0.231), dark: (1.0, 0.420, 0.435))

    static let cardRadius: CGFloat = 20
    static let controlRadius: CGFloat = 14
    static let compactRadius: CGFloat = 10
    static let hairline = Color(.separator).opacity(0.28)

    static func ink(for tint: Color) -> Color {
        switch tint {
        case primary: return primaryInk
        case accent: return accentInk
        case warning: return warningInk
        default: return tint
        }
    }

    private static func dynamic(
        light: (Double, Double, Double),
        dark: (Double, Double, Double)
    ) -> Color {
        Color(uiColor: UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: value.0, green: value.1, blue: value.2, alpha: 1)
        })
    }
}

struct AppCardModifier: ViewModifier {
    var fill: Color = AppTheme.card
    var stroke: Color = .clear

    func body(content: Content) -> some View {
        content
            .background(fill, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                    .stroke(stroke, lineWidth: 1)
            )
    }
}

struct AppChipModifier: ViewModifier {
    var tint: Color = AppTheme.primary
    var isFilled = false

    func body(content: Content) -> some View {
        content
            .font(.caption.weight(.medium))
            .lineLimit(1)
            .foregroundStyle(isFilled ? .white : AppTheme.ink(for: tint))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                isFilled ? tint : AppTheme.ink(for: tint).opacity(0.12),
                in: Capsule()
            )
    }
}

extension View {
    func appCard(fill: Color = AppTheme.card, stroke: Color = .clear) -> some View {
        modifier(AppCardModifier(fill: fill, stroke: stroke))
    }

    func appChip(tint: Color = AppTheme.primary, isFilled: Bool = false) -> some View {
        modifier(AppChipModifier(tint: tint, isFilled: isFilled))
    }
}
