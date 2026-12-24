import SwiftUI

// MARK: - Motion
// 每個動作一種動態語意。規則與廢棄清單見 VISUAL_SYSTEM.md。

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

enum AppMotion {
    enum Intent {
        /// 手指觸碰：即時，不搶戲。
        case respond
        /// 版面或狀態改變：平順落位。
        case settle
        /// 新內容到達：輕微彈性。
        case arrive
        /// 完成或收藏：唯一容許明顯回彈的時刻。
        case celebrate
    }

    static func animation(_ intent: Intent = .settle, reduceMotion: Bool) -> Animation? {
        guard !reduceMotion else { return nil }
        switch intent {
        case .respond: return .snappy(duration: 0.18)
        case .settle: return .smooth(duration: 0.30)
        case .arrive: return .spring(duration: 0.42, bounce: 0.18)
        case .celebrate: return .spring(duration: 0.55, bounce: 0.38)
        }
    }
}

/// 元素由邊度嚟，就由邊度出現。
enum AppRevealStyle {
    case content
    case banner
    case chip

    func transition(reduceMotion: Bool) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        switch self {
        case .content:
            return .asymmetric(
                insertion: .opacity.combined(with: .scale(scale: 0.97, anchor: .top)),
                removal: .opacity
            )
        case .banner:
            return .opacity.combined(with: .offset(y: -14))
        case .chip:
            return .opacity.combined(with: .scale(scale: 0.6, anchor: .leading))
        }
    }
}

private struct AppRevealModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    let style: AppRevealStyle

    func body(content: Content) -> some View {
        content.transition(style.transition(reduceMotion: reduceMotion))
    }
}

private struct AppMotionModifier<Value: Equatable>: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    let intent: AppMotion.Intent
    let value: Value

    func body(content: Content) -> some View {
        content.animation(
            AppMotion.animation(intent, reduceMotion: reduceMotion),
            value: value
        )
    }
}

extension View {
    func appReveal(_ style: AppRevealStyle = .content) -> some View {
        modifier(AppRevealModifier(style: style))
    }

    func appMotion<Value: Equatable>(
        _ intent: AppMotion.Intent = .settle,
        value: Value
    ) -> some View {
        modifier(AppMotionModifier(intent: intent, value: value))
    }
}

// MARK: - Touch

/// 卡片按壓。ButtonStyle 會在捲動時自動取消，不會與 ScrollView 爭手勢。
struct PressableCardStyle: ButtonStyle {
    @Environment(\.appReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(
                AppMotion.animation(.respond, reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
    }
}

/// 每個畫面唯一的主要行動。停用時明確變灰。
struct PrimaryActionStyle: ButtonStyle {
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                isEnabled ? AppTheme.primary : Color(.tertiarySystemFill),
                in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
            )
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(
                AppMotion.animation(.respond, reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
    }
}

/// 登入／註冊輸入框：焦點由邊框說明。
private struct AppFieldModifier: ViewModifier {
    let isFocused: Bool
    let hasError: Bool

    private var stroke: Color {
        if hasError { return .red }
        return isFocused ? AppTheme.primaryInk : AppTheme.hairline
    }

    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(
                AppTheme.card,
                in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                    .stroke(stroke, lineWidth: isFocused || hasError ? 2 : 1)
            }
            .appMotion(.respond, value: isFocused)
    }
}

/// 出錯＝搖頭。只在錯誤出現時搖一次。
private struct ShakeModifier: ViewModifier {
    @Environment(\.appReduceMotion) private var reduceMotion
    let trigger: Int

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            content.keyframeAnimator(initialValue: CGFloat.zero, trigger: trigger) { view, x in
                view.offset(x: x)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(-9, duration: 0.07)
                    CubicKeyframe(8, duration: 0.08)
                    CubicKeyframe(-5, duration: 0.08)
                    CubicKeyframe(3, duration: 0.07)
                    CubicKeyframe(0, duration: 0.08)
                }
            }
        }
    }
}

extension View {
    func appField(isFocused: Bool = false, hasError: Bool = false) -> some View {
        modifier(AppFieldModifier(isFocused: isFocused, hasError: hasError))
    }

    func shakes(on trigger: Int) -> some View {
        modifier(ShakeModifier(trigger: trigger))
    }
}

/// 內容短時置中，字級放大後可以捲動，唔會截字。
struct CenteredScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                content
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

// MARK: - Shapes

/// VetMap 的識別輪廓：一個有耳仔的頭。用於頭像、空狀態及品牌標記。
struct PetHeadShape: Shape {
    func path(in rect: CGRect) -> Path {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(0.05, 0.50))
        path.addLine(to: p(0.07, 0.12))
        path.addQuadCurve(to: p(0.18, 0.06), control: p(0.08, 0.01))
        path.addLine(to: p(0.36, 0.17))
        path.addQuadCurve(to: p(0.64, 0.17), control: p(0.50, 0.13))
        path.addLine(to: p(0.82, 0.06))
        path.addQuadCurve(to: p(0.93, 0.12), control: p(0.92, 0.01))
        path.addLine(to: p(0.95, 0.50))
        path.addCurve(to: p(0.50, 0.98), control1: p(1.00, 0.82), control2: p(0.76, 0.98))
        path.addCurve(to: p(0.05, 0.50), control1: p(0.24, 0.98), control2: p(0.00, 0.82))
        path.closeSubpath()
        return path
    }
}

/// 地圖針：尖端就是座標。
struct MapPinShape: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = rect.width / 2
        let center = CGPoint(x: rect.midX, y: rect.minY + radius)
        var path = Path()
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(150),
            endAngle: .degrees(30),
            clockwise: false
        )
        path.addQuadCurve(
            to: CGPoint(x: rect.midX, y: rect.maxY),
            control: CGPoint(x: rect.midX + radius * 0.42, y: rect.minY + rect.height * 0.78)
        )
        path.addQuadCurve(
            to: CGPoint(
                x: center.x + radius * cos(.pi * 5 / 6),
                y: center.y + radius * sin(.pi * 5 / 6)
            ),
            control: CGPoint(x: rect.midX - radius * 0.42, y: rect.minY + rect.height * 0.78)
        )
        path.closeSubpath()
        return path
    }
}

/// 心電圖：只屬於急需模式。
struct PulseLineShape: Shape {
    func path(in rect: CGRect) -> Path {
        let points: [(CGFloat, CGFloat)] = [
            (0, 0.5), (0.28, 0.5), (0.36, 0.34), (0.44, 0.5),
            (0.50, 0.06), (0.58, 0.96), (0.65, 0.5), (0.76, 0.40), (0.82, 0.5), (1, 0.5),
        ]
        var path = Path()
        path.addLines(points.map {
            CGPoint(x: rect.minX + $0.0 * rect.width, y: rect.minY + $0.1 * rect.height)
        })
        return path
    }
}

struct CheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.55))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.36, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}

private struct ArcShape: Shape {
    /// true：︶ 瞓着；false：︵ 開心。
    let droops: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let edge = droops ? rect.minY : rect.maxY
        let control = droops ? rect.maxY + rect.height : rect.minY - rect.height
        path.move(to: CGPoint(x: rect.minX, y: edge))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: edge),
            control: CGPoint(x: rect.midX, y: control)
        )
        return path
    }
}

// MARK: - Pet face

enum PetMood {
    /// 搵緊：眼睛左右望。
    case searching
    /// 未有內容：瞓着。
    case sleeping
    /// 出錯：望住你。
    case alert
    /// 完成。
    case happy
}

struct PetFace: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    let mood: PetMood
    var size: CGFloat = 84
    var tint: Color = AppTheme.primaryInk
    @State private var arrived = false
    @State private var glance = 0

    var body: some View {
        ZStack {
            PetHeadShape().fill(tint)
            ZStack { eyes }
                .offset(y: size * 0.06)
            Ellipse()
                .fill(AppTheme.card)
                .frame(width: size * 0.10, height: size * 0.07)
                .offset(y: size * 0.21)
        }
        .frame(width: size, height: size)
        .offset(y: arrived || reduceMotion ? 0 : size * 0.45)
        .frame(width: size, height: size)
        .clipped()
        .onAppear {
            withAnimation(AppMotion.animation(.arrive, reduceMotion: reduceMotion)) {
                arrived = true
            }
            glance += 1
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var eyes: some View {
        switch mood {
        case .searching:
            eyeWhites
            if reduceMotion {
                pupils.offset(x: size * 0.03)
            } else {
                let reach = size * 0.035
                pupils.keyframeAnimator(initialValue: CGFloat.zero, trigger: glance) { view, look in
                    view.offset(x: look)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(-reach, duration: 0.45)
                        LinearKeyframe(-reach, duration: 0.35)
                        CubicKeyframe(reach, duration: 0.35)
                        LinearKeyframe(reach, duration: 0.40)
                        CubicKeyframe(0, duration: 0.30)
                    }
                }
            }
        case .alert:
            eyeWhites
            pupils
        case .sleeping:
            arcEyes(droops: true)
        case .happy:
            arcEyes(droops: false)
        }
    }

    private var eyeWhites: some View {
        eyePair(diameter: size * 0.17, color: AppTheme.card)
    }

    private var pupils: some View {
        eyePair(diameter: size * 0.09, color: tint)
    }

    /// 兩眼圓心距離固定，眼白同眼珠先會對齊。
    private func eyePair(diameter: CGFloat, color: Color) -> some View {
        HStack(spacing: size * 0.37 - diameter) {
            ForEach(0..<2, id: \.self) { _ in
                Circle()
                    .fill(color)
                    .frame(width: diameter, height: diameter)
            }
        }
    }

    private func arcEyes(droops: Bool) -> some View {
        HStack(spacing: size * 0.20) {
            ForEach(0..<2, id: \.self) { _ in
                ArcShape(droops: droops)
                    .stroke(
                        AppTheme.card,
                        style: StrokeStyle(lineWidth: max(2, size * 0.035), lineCap: .round)
                    )
                    .frame(width: size * 0.17, height: size * 0.05)
            }
        }
    }
}

// MARK: - Loading

/// 一步一步行緊過嚟。取代全頁轉圈。
struct PawTrailLoader: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    var message: LocalizedStringKey?

    init(_ message: LocalizedStringKey? = nil) {
        self.message = message
    }

    var body: some View {
        VStack(spacing: 12) {
            if reduceMotion {
                trail(time: nil)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 20)) { timeline in
                    trail(time: timeline.date.timeIntervalSinceReferenceDate)
                }
            }
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(message ?? "載入中…"))
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func trail(time: TimeInterval?) -> some View {
        HStack(spacing: 10) {
            ForEach(0..<4, id: \.self) { index in
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 15))
                    .rotationEffect(.degrees(78))
                    .offset(y: index.isMultiple(of: 2) ? -6 : 6)
                    .foregroundStyle(AppTheme.primaryInk)
                    .opacity(opacity(of: index, at: time))
            }
        }
        .frame(height: 34)
    }

    private func opacity(of index: Int, at time: TimeInterval?) -> Double {
        guard let time else { return 0.55 }
        let cycle = 1.7
        let age = (time - Double(index) * 0.26 + cycle)
            .truncatingRemainder(dividingBy: cycle)
        return max(0.14, 1 - age / 1.25)
    }
}

/// 骨架與真實卡片同形，只以呼吸表示等待。
struct ClinicSkeletonCard: View {
    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            layout
        } else {
            layout.phaseAnimator([1.0, 0.45]) { view, opacity in
                view.opacity(opacity)
            } animation: { _ in
                .easeInOut(duration: 0.85)
            }
        }
    }

    private var layout: some View {
        HStack(alignment: .top, spacing: 12) {
            PetHeadShape()
                .fill(AppTheme.skeleton)
                .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 9) {
                bar(width: 150, height: 15)
                bar(width: 220, height: 11)
                bar(width: 92, height: 20)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .appCard()
        .accessibilityHidden(true)
    }

    private func bar(width: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .fill(AppTheme.skeleton)
            .frame(maxWidth: width)
            .frame(height: height)
    }
}

// MARK: - Success

/// 一筆畫完的剔。由使用者自己關閉，VoiceOver 不用追時間。
struct SuccessSeal: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    @AccessibilityFocusState private var isFocused: Bool
    let title: LocalizedStringKey
    var message: LocalizedStringKey?
    let onDone: () -> Void

    @State private var ring: CGFloat = 0
    @State private var check: CGFloat = 0
    @State private var paws = false

    var body: some View {
        ZStack {
            AppTheme.screenBackground
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 18) {
                    mark
                        .padding(.top, 72)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.title2.weight(.bold))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($isFocused)
                    if let message {
                        Text(message)
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    Button("完成", action: onDone)
                        .buttonStyle(PrimaryActionStyle())
                        .padding(.top, 12)
                }
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(maxWidth: 420)
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityAddTraits(.isModal)
        .onAppear(perform: play)
    }

    private var mark: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: ring)
                .stroke(AppTheme.primaryInk, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
            CheckShape()
                .trim(from: 0, to: check)
                .stroke(
                    AppTheme.primaryInk,
                    style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 40, height: 30)
            ForEach(0..<5, id: \.self) { index in
                let angle = Double(index) * 36 - 162
                let distance: Double = paws ? 78 : 40
                Image(systemName: "pawprint.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(AppTheme.accentInk)
                    .rotationEffect(.degrees(angle + 90))
                    .offset(
                        x: cos(angle * .pi / 180) * distance,
                        y: sin(angle * .pi / 180) * distance
                    )
                    .scaleEffect(paws ? 1 : 0.3)
                    .opacity(paws ? 1 : 0)
            }
        }
        .frame(width: 96, height: 96)
    }

    private func play() {
        isFocused = true
        guard !reduceMotion else {
            ring = 1
            check = 1
            paws = true
            return
        }
        withAnimation(.easeOut(duration: 0.40)) { ring = 1 }
        withAnimation(.easeOut(duration: 0.24).delay(0.30)) { check = 1 }
        withAnimation(.spring(duration: 0.55, bounce: 0.38).delay(0.46)) { paws = true }
    }
}
