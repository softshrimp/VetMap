import SwiftUI

// MARK: - 有機質感背景
// 用 Canvas 生成微粒紋理取代純色 gray background
// 靈感來自診所木質櫃枱 / 溫暖紙紋

struct OrganicBackgroundModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var grainOpacity: Double = 0.035
    var grainCount: Int = 600

    private var baseColor: Color {
        colorScheme == .dark
            ? Color(red: 0.10, green: 0.09, blue: 0.08)
            : Color(red: 0.98, green: 0.96, blue: 0.93)
    }

    private var grainColor: Color {
        colorScheme == .dark ? .white : .brown
    }

    func body(content: Content) -> some View {
        let grain = grainColor
        return content
            .background(
                ZStack {
                    baseColor

                    Canvas { context, size in
                        var rng = SeededRandom(seed: 42)
                        for _ in 0..<grainCount {
                            let x = rng.next() * size.width
                            let y = rng.next() * size.height
                            let radius = rng.next() * 1.5 + 0.3
                            let alpha = rng.next() * grainOpacity

                            let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
                            context.fill(
                                Path(ellipseIn: rect),
                                with: .color(grain.opacity(alpha))
                            )
                        }
                    }
                    .allowsHitTesting(false)
                }
            )
    }
}

/// 簡單 deterministic pseudo-random (Canvas 不支援系統 random 因每次 render 結果不同)
private struct SeededRandom {
    private var value: UInt64

    init(seed: Int) {
        self.value = UInt64(bitPattern: Int64(seed))
    }

    mutating func next() -> Double {
        value = value &* 6364136223846793005 &+ 1442695040888963407
        let bits = Double(value >> 2) / Double(UInt64.max)
        return bits
    }
}

// MARK: - 卡片點按縮放

struct PressScaleModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    @GestureState private var isPressed = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(isPressed && !reduceMotion ? 0.985 : 1.0)
            .animation(AppMotion.animation(reduceMotion: reduceMotion), value: isPressed)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .updating($isPressed) { _, state, _ in state = true }
            )
    }
}

private struct AppMotionReduceOverrideKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Internal Cloud-test override; the system preference always wins.
    var appMotionReduceOverride: Bool {
        get { self[AppMotionReduceOverrideKey.self] }
        set { self[AppMotionReduceOverrideKey.self] = newValue }
    }

    var appReduceMotion: Bool {
        accessibilityReduceMotion || appMotionReduceOverride
    }
}

/// Short, consistent motion that keeps text readable and controls responsive.
enum AppMotion {
    static func animation(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .smooth(duration: 0.24)
    }

    static func snappy(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: 0.22, extraBounce: 0.04)
    }

    static func press(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .snappy(duration: 0.16, extraBounce: 0)
    }

    static func fluid(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.86, blendDuration: 0.1)
    }

    static func staggeredEntrance(index: Int, reduceMotion: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        let clampedIndex = min(max(index, 0), 7)
        return .spring(response: 0.34, dampingFraction: 0.86)
            .delay(Double(clampedIndex) * 0.032)
    }

    static func pulse(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 1.8).repeatForever(autoreverses: false)
    }

    static func transition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .opacity
                    .combined(with: .offset(y: 6))
                    .combined(with: .scale(scale: 0.985, anchor: .top)),
                removal: .opacity
                    .combined(with: .scale(scale: 0.98, anchor: .top))
            )
    }

    static func scalePop(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .scale(scale: 0.86).combined(with: .opacity)
    }

    static func inlineBanner(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .opacity
                    .combined(with: .move(edge: .top))
                    .combined(with: .scale(scale: 0.98, anchor: .top)),
                removal: .opacity
                    .combined(with: .scale(scale: 0.98, anchor: .top))
            )
    }

    static func bottomDock(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .move(edge: .bottom).combined(with: .opacity)
    }

    static func listRow(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .opacity
                    .combined(with: .offset(y: 10))
                    .combined(with: .scale(scale: 0.98)),
                removal: .opacity
                    .combined(with: .scale(scale: 0.96))
            )
    }

    static func topBannerTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .move(edge: .top).combined(with: .opacity)
    }
}

/// Scroll-safe, immediately interruptible tactile card button style (uses ButtonStyle.isPressed, never DragGesture).
struct AppCardButtonStyle: ButtonStyle {
    @Environment(\.appReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(AppMotion.press(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == AppCardButtonStyle {
    static var appCard: AppCardButtonStyle { AppCardButtonStyle() }
}

private struct AppRevealModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(AppMotion.transition(reduceMotion: reduceMotion))
    }
}

private struct AppPopModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(AppMotion.scalePop(reduceMotion: reduceMotion))
    }
}

private struct AppBannerModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(AppMotion.inlineBanner(reduceMotion: reduceMotion))
    }
}

private struct AppBottomDockModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(AppMotion.bottomDock(reduceMotion: reduceMotion))
    }
}

private struct AppListRowModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(AppMotion.listRow(reduceMotion: reduceMotion))
    }
}

private struct AppMotionModifier<Value: Equatable>: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    let value: Value

    func body(content: Content) -> some View {
        content.animation(AppMotion.animation(reduceMotion: reduceMotion), value: value)
    }
}

private struct AppSnappyMotionModifier<Value: Equatable>: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    let value: Value

    func body(content: Content) -> some View {
        content.animation(AppMotion.snappy(reduceMotion: reduceMotion), value: value)
    }
}

private struct AppFluidMotionModifier<Value: Equatable>: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    let value: Value

    func body(content: Content) -> some View {
        content.animation(AppMotion.fluid(reduceMotion: reduceMotion), value: value)
    }
}

private struct AppStaggeredEntranceModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    let index: Int
    @State private var appeared = false

    func body(content: Content) -> some View {
        let isVisible = appeared || reduceMotion
        content
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 8)
            .onAppear {
                guard !appeared else { return }
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(AppMotion.staggeredEntrance(index: index, reduceMotion: false)) {
                        appeared = true
                    }
                }
            }
    }
}

// MARK: - View Extensions

extension View {
    func appReveal() -> some View {
        modifier(AppRevealModifier())
    }

    func appPop() -> some View {
        modifier(AppPopModifier())
    }

    func appBanner() -> some View {
        modifier(AppBannerModifier())
    }

    func appBottomDock() -> some View {
        modifier(AppBottomDockModifier())
    }

    func appListRow() -> some View {
        modifier(AppListRowModifier())
    }

    func appMotion<Value: Equatable>(value: Value) -> some View {
        modifier(AppMotionModifier(value: value))
    }

    func appSnappyMotion<Value: Equatable>(value: Value) -> some View {
        modifier(AppSnappyMotionModifier(value: value))
    }

    func appFluidMotion<Value: Equatable>(value: Value) -> some View {
        modifier(AppFluidMotionModifier(value: value))
    }

    func appStaggeredEntrance(index: Int) -> some View {
        modifier(AppStaggeredEntranceModifier(index: index))
    }

    /// 有機微粒紋理背景
    func organicBackground(grainOpacity: Double = 0.035) -> some View {
        modifier(OrganicBackgroundModifier(grainOpacity: grainOpacity))
    }

    /// 卡片點按縮放效果
    func pressScale() -> some View {
        modifier(PressScaleModifier())
    }
}

#Preview {
    ScrollView {
        VStack(spacing: 16) {
            ForEach(0..<3) { _ in
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.systemBackground))
                    .frame(height: 80)
                    .pressScale()
            }
        }
        .padding()
    }
    .organicBackground()
}
