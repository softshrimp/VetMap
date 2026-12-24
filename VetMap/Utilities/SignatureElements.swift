import SwiftUI

// MARK: - Favourite

/// 收藏＝心由底注滿，然後「撲通、撲通」兩下。同步時輕輕脈動，不以轉圈遮住個心。
struct HeartToggleLabel: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    let isOn: Bool
    let isUpdating: Bool
    @State private var beats = 0

    var body: some View {
        heart
            .symbolEffect(.pulse, isActive: isUpdating && !reduceMotion)
            .onChange(of: isOn) { _, isOn in
                // 背景同步亦會改變收藏狀態；只有使用者自己按落去先跳動。
                guard isOn, isUpdating else { return }
                beats += 1
            }
    }

    @ViewBuilder
    private var heart: some View {
        if reduceMotion {
            filledHeart
        } else {
            filledHeart.keyframeAnimator(initialValue: CGFloat(1), trigger: beats) { view, scale in
                view.scaleEffect(scale)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(1, duration: 0.12)
                    CubicKeyframe(1.28, duration: 0.11)
                    CubicKeyframe(0.96, duration: 0.12)
                    CubicKeyframe(1.16, duration: 0.11)
                    SpringKeyframe(1, duration: 0.32)
                }
            }
        }
    }

    private var filledHeart: some View {
        Image(systemName: "heart")
            .foregroundStyle(isOn ? AppTheme.heart : Color.secondary)
            .overlay {
                Image(systemName: "heart.fill")
                    .foregroundStyle(AppTheme.heart)
                    .mask(alignment: .bottom) {
                        Rectangle()
                            .scaleEffect(y: isOn ? 1 : 0, anchor: .bottom)
                    }
            }
            .font(.title3)
            .appMotion(value: isOn)
    }
}

// MARK: - Map pin

/// 營業中：綠針＋白點；其他：品牌色針。形狀同顏色都分得到，不靠顏色獨力說明。
struct ClinicPin: View {
    let isOpen: Bool
    let isSelected: Bool
    /// 地圖縮得遠時，未揀嘅診所收細做圓點，避免大針互相遮住。
    var isCompact = false

    private var showsDot: Bool { isCompact && !isSelected }

    var body: some View {
        ZStack(alignment: .bottom) {
            if showsDot {
                dot.transition(.scale(scale: 0.4, anchor: .bottom).combined(with: .opacity))
            } else {
                pin.transition(.scale(scale: 0.4, anchor: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: 30, height: 39, alignment: .bottom)
        .contentShape(Rectangle())
        .appMotion(.arrive, value: showsDot)
    }

    /// 開門中＝空心，其他＝實心；唔會淨係靠顏色分辨。
    private var dot: some View {
        Circle()
            .fill(isOpen ? AppTheme.open : AppTheme.primary)
            .overlay {
                if isOpen {
                    Circle().fill(.white).frame(width: 6, height: 6)
                }
            }
            .overlay { Circle().stroke(.white, lineWidth: 2) }
            .frame(width: 16, height: 16)
            .shadow(color: .black.opacity(0.16), radius: 2, y: 1)
    }

    private var pin: some View {
        MapPinShape()
            .fill(isOpen ? AppTheme.open : AppTheme.primary)
            .overlay { MapPinShape().stroke(.white, lineWidth: 2) }
            .overlay(alignment: .top) {
                Image(systemName: "cross.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
            }
            .overlay(alignment: .topTrailing) {
                if isOpen {
                    Circle()
                        .fill(.white)
                        .frame(width: 11, height: 11)
                        .overlay { Circle().fill(AppTheme.open).frame(width: 7, height: 7) }
                        .offset(x: 3, y: -2)
                }
            }
            .frame(width: 30, height: 39)
            .shadow(color: .black.opacity(isSelected ? 0.30 : 0.16), radius: isSelected ? 6 : 2, y: 2)
            .scaleEffect(isSelected ? 1.34 : 1, anchor: .bottom)
            .appMotion(.arrive, value: isSelected)
    }
}

// MARK: - Live status

/// 「而家開緊」專用。
struct LiveDot: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    var size: CGFloat = 7

    var body: some View {
        Circle()
            .fill(AppTheme.open)
            .frame(width: size, height: size)
            .background {
                if !reduceMotion {
                    Circle()
                        .fill(AppTheme.open)
                        .phaseAnimator([false, true]) { view, expanded in
                            view
                                .scaleEffect(expanded ? 2.3 : 1)
                                .opacity(expanded ? 0 : 0.45)
                        } animation: { expanded in
                            expanded ? .easeOut(duration: 1.5) : .linear(duration: 0.01)
                        }
                }
            }
            .accessibilityHidden(true)
    }
}

/// 啟動急需模式時畫一次心電圖，然後靜止。
struct UrgentPulse: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    let isActive: Bool

    var body: some View {
        PulseLineShape()
            .trim(from: 0, to: isActive ? 1 : 0)
            .stroke(.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .frame(width: 44, height: 18)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.75), value: isActive)
            .accessibilityHidden(true)
    }
}

// MARK: - Opening hours

/// 今日 24 小時一眼睇晒：綠段＝開門，直線＝而家。
struct TodayHoursBar: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    let intervals: [ClinicHoursInterval]
    /// 尋日過咗午夜仲開緊嘅時段。
    let previousDayIntervals: [ClinicHoursInterval]
    let now: Date
    @State private var grown = false

    /// 以全日比例 0...1 表示。
    nonisolated static func segments(
        today: [ClinicHoursInterval],
        previousDay: [ClinicHoursInterval]
    ) -> [ClosedRange<Double>] {
        var result: [ClosedRange<Double>] = []
        for interval in previousDay {
            guard let opens = minutes(interval.opensAt),
                  let closes = minutes(interval.closesAt),
                  closes < opens, closes > 0 else { continue }
            result.append(0...Double(closes) / 1_440)
        }
        for interval in today {
            guard let opens = minutes(interval.opensAt),
                  let closes = minutes(interval.closesAt),
                  opens < 1_440, opens != closes else { continue }
            let end = closes < opens ? 1_440 : closes
            result.append(Double(opens) / 1_440...Double(end) / 1_440)
        }
        return result
    }

    nonisolated static func minutes(_ value: String) -> Int? {
        let parts = value.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...24).contains(hour), (0..<60).contains(minute),
              hour < 24 || minute == 0 else { return nil }
        return hour * 60 + minute
    }

    private var nowFraction: Double {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
        let parts = calendar.dateComponents([.hour, .minute], from: now)
        return Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0)) / 1_440
    }

    var body: some View {
        VStack(spacing: 5) {
            GeometryReader { proxy in
                let width = proxy.size.width
                let segments = Self.segments(today: intervals, previousDay: previousDayIntervals)
                ZStack(alignment: .leading) {
                    Capsule().fill(AppTheme.skeleton)
                    ForEach(Array(segments.enumerated()), id: \.offset) { _, segment in
                        Capsule()
                            .fill(AppTheme.open)
                            .frame(width: max(4, (segment.upperBound - segment.lowerBound) * width))
                            .scaleEffect(x: grown ? 1 : 0, anchor: .leading)
                            .offset(x: segment.lowerBound * width)
                    }
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: 3, height: 20)
                        .offset(x: min(max(nowFraction * width - 1.5, 0), width - 3))
                }
                .frame(maxHeight: .infinity)
            }
            .frame(height: 20)
            .frame(maxWidth: .infinity)

            HStack {
                ForEach(["00", "06", "12", "18", "24"], id: \.self) { hour in
                    Text(verbatim: hour)
                    if hour != "24" { Spacer(minLength: 0) }
                }
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .onAppear {
            withAnimation(AppMotion.animation(.arrive, reduceMotion: reduceMotion)) {
                grown = true
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Rating

/// 可以逐粒撳，亦可以一掃而過；每過一粒有一下觸感。
struct RatingInput: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    @Binding var rating: Int
    private let starWidth: CGFloat = 46

    var body: some View {
        HStack(spacing: 0) {
            ForEach(1...5, id: \.self) { value in
                Button {
                    rating = value
                } label: {
                    Image(systemName: value <= rating ? "star.fill" : "star")
                        .font(.title)
                        .foregroundStyle(
                            value <= rating ? AppTheme.warningInk : Color.secondary.opacity(0.45)
                        )
                        .scaleEffect(value == rating && !reduceMotion ? 1.16 : 1)
                        .frame(width: starWidth, height: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(value) 星")
                .accessibilityAddTraits(value == rating ? .isSelected : [])
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 10)
                .onChanged { drag in
                    guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                    let star = Int(drag.location.x / starWidth) + 1
                    rating = min(max(star, 1), 5)
                }
        )
        .appMotion(.celebrate, value: rating)
        .sensoryFeedback(.selection, trigger: rating)
    }
}

/// 平均分旁邊一定要見到分佈，5.0（1 則）同 4.6（80 則）唔係同一回事。
struct RatingSummary: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    let ratings: [Int]
    @State private var grown = false

    private var average: Double {
        ratings.isEmpty ? 0 : Double(ratings.reduce(0, +)) / Double(ratings.count)
    }

    var body: some View {
        HStack(spacing: 18) {
            VStack(spacing: 2) {
                Text(verbatim: String(format: "%.1f", average))
                    .font(.system(.largeTitle, design: .rounded).weight(.bold))
                    .monospacedDigit()
                Text("\(ratings.count) 則評價")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            VStack(spacing: 5) {
                ForEach((1...5).reversed(), id: \.self) { value in
                    HStack(spacing: 7) {
                        Text(verbatim: "\(value)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Capsule()
                            .fill(AppTheme.skeleton)
                            .overlay {
                                Capsule()
                                    .fill(AppTheme.warningInk)
                                    .scaleEffect(x: grown ? share(of: value) : 0, anchor: .leading)
                            }
                            .clipShape(Capsule())
                            .frame(height: 6)
                    }
                }
            }
        }
        .onAppear {
            withAnimation(AppMotion.animation(.arrive, reduceMotion: reduceMotion)) {
                grown = true
            }
        }
        .appMotion(value: ratings)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            Text("\(ratings.count) 則評價") + Text(verbatim: " \(String(format: "%.1f", average))/5")
        )
    }

    private func share(of value: Int) -> CGFloat {
        guard !ratings.isEmpty else { return 0 }
        return CGFloat(ratings.filter { $0 == value }.count) / CGFloat(ratings.count)
    }
}

// MARK: - Chat

/// 尾巴指住講嘢嗰個人。
struct ChatBubbleShape: Shape {
    let isMine: Bool

    func path(in rect: CGRect) -> Path {
        let radius = min(18, rect.height / 2)
        return UnevenRoundedRectangle(
            topLeadingRadius: radius,
            bottomLeadingRadius: isMine ? radius : 5,
            bottomTrailingRadius: isMine ? 5 : radius,
            topTrailingRadius: radius,
            style: .continuous
        ).path(in: rect)
    }
}

// MARK: - Onboarding

/// 用產品真實元件講故事，而唔係用 icon 圈圈。
struct OnboardingScene: View {
    enum Story: Equatable {
        case care
        case discover
        case share
    }

    @Environment(\.appReduceMotion) private var reduceMotion
    let story: Story
    let isCurrent: Bool
    @State private var step = 0

    var body: some View {
        ZStack {
            switch story {
            case .care: care
            case .discover: discover
            case .share: share
            }
        }
        .frame(width: 280, height: 210)
        .accessibilityHidden(true)
        .task(id: isCurrent) {
            guard isCurrent else { return }
            if reduceMotion {
                step = 4
                return
            }
            step = 0
            for next in 1...4 {
                do {
                    try await Task.sleep(for: .milliseconds(next == 1 ? 180 : 230))
                } catch {
                    return
                }
                withAnimation(AppMotion.animation(.celebrate, reduceMotion: false)) {
                    step = next
                }
            }
        }
    }

    private var care: some View {
        ZStack {
            PetFace(mood: .happy, size: 156)
            Image(systemName: "heart.fill")
                .font(.system(size: 46))
                .foregroundStyle(AppTheme.heart)
                .scaleEffect(step >= 2 ? 1 : 0.2, anchor: .bottomLeading)
                .opacity(step >= 2 ? 1 : 0)
                .offset(x: 88, y: -72)
        }
    }

    private var discover: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(AppTheme.card)
            Path { path in
                path.move(to: CGPoint(x: 0, y: 128))
                path.addCurve(
                    to: CGPoint(x: 280, y: 70),
                    control1: CGPoint(x: 90, y: 60),
                    control2: CGPoint(x: 170, y: 180)
                )
                path.move(to: CGPoint(x: 92, y: 0))
                path.addLine(to: CGPoint(x: 128, y: 210))
                path.move(to: CGPoint(x: 206, y: 0))
                path.addLine(to: CGPoint(x: 188, y: 210))
            }
            .stroke(AppTheme.skeleton, lineWidth: 13)
            pin(at: CGSize(width: -84, height: -18), step: 1, isOpen: false)
            pin(at: CGSize(width: 82, height: -44), step: 2, isOpen: false)
            pin(at: CGSize(width: 14, height: 26), step: 3, isOpen: true)
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func pin(at offset: CGSize, step target: Int, isOpen: Bool) -> some View {
        ClinicPin(isOpen: isOpen, isSelected: isOpen && step >= 4)
            .offset(y: step >= target ? 0 : -60)
            .opacity(step >= target ? 1 : 0)
            .offset(offset)
    }

    private var share: some View {
        ZStack {
            card(tilt: -5)
                .offset(x: -16, y: -34)
                .opacity(step >= 1 ? 0.55 : 0)
            card(tilt: 3)
                .offset(x: 14, y: step >= 2 ? 30 : 60)
                .opacity(step >= 2 ? 1 : 0)
        }
    }

    private func card(tilt: Double) -> some View {
        HStack(spacing: 12) {
            PetHeadShape()
                .fill(AppTheme.accentInk)
                .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 3) {
                    ForEach(0..<5, id: \.self) { _ in
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(AppTheme.warningInk)
                            .scaleEffect(step >= 3 ? 1 : 0.4)
                    }
                }
                Capsule().fill(AppTheme.skeleton).frame(width: 122, height: 9)
                Capsule().fill(AppTheme.skeleton).frame(width: 84, height: 9)
            }
        }
        .padding(16)
        .background(AppTheme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.10), radius: 12, y: 5)
        .rotationEffect(.degrees(tilt))
    }
}
