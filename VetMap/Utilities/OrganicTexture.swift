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

    static func transition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .opacity.combined(with: .offset(y: 8)),
                removal: .opacity.combined(with: .offset(y: -4))
            )
    }
}

private struct AppRevealModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(AppMotion.transition(reduceMotion: reduceMotion))
    }
}

private struct AppMotionModifier<Value: Equatable>: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    let value: Value

    func body(content: Content) -> some View {
        content.animation(AppMotion.animation(reduceMotion: reduceMotion), value: value)
    }
}

// MARK: - View Extensions

extension View {
    func appReveal() -> some View {
        modifier(AppRevealModifier())
    }

    func appMotion<Value: Equatable>(value: Value) -> some View {
        modifier(AppMotionModifier(value: value))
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
