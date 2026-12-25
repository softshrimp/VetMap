import SwiftUI

struct OnboardingView: View {
    private struct OnboardingPage {
        let icon: String
        let accentIcon: String
        let title: LocalizedStringKey
        let subtitle: LocalizedStringKey
        let tint: Color
    }

    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var indicatorNamespace
    @State private var currentPage = 0
    @State private var isBreathing = false

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "heart.fill",
            accentIcon: "pawprint.fill",
            title: "歡迎來到 VetMap",
            subtitle: "搵到最可靠嘅獸醫診所\n為毛孩揀最好嘅照顧",
            tint: Color(red: 0.91, green: 0.66, blue: 0.22)  // warm amber
        ),
        OnboardingPage(
            icon: "mappin.and.ellipse",
            accentIcon: "magnifyingglass",
            title: "地圖搜尋",
            subtitle: "瀏覽附近診所、睇真實評價\n比較費用、一鍵導航",
            tint: Color(red: 0.24, green: 0.48, blue: 0.36)  // sage green
        ),
        OnboardingPage(
            icon: "star.fill",
            accentIcon: "bubble.left.fill",
            title: "社群分享",
            subtitle: "寫評價、分享報價\n幫其他毛孩家長做明智選擇",
            tint: Color(red: 0.91, green: 0.66, blue: 0.22)  // warm amber
        ),
    ]

    // MARK: - Warm palette
    private var backgroundSurface: Color {
        colorScheme == .dark
            ? Color(red: 0.10, green: 0.09, blue: 0.08)
            : Color(red: 0.98, green: 0.96, blue: 0.92)
    }
    private let warmAmber = Color(red: 0.91, green: 0.66, blue: 0.22)
    private let sageGreen = Color(red: 0.24, green: 0.48, blue: 0.36)
    private var ctaTint: Color { AppTheme.primary }
    private var linkTint: Color { colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary }

    var body: some View {
        ZStack {
            // 暖色奶油 / 暖炭背景 + 微粒紋理
            backgroundSurface.ignoresSafeArea()

            // Subtle pawprint pattern overlay
            GeometryReader { proxy in
                Canvas { context, size in
                    guard let pawprint = context.resolveSymbol(id: "pawprint") else { return }
                    let spacing: CGFloat = 60
                    var x: CGFloat = -20
                    var y: CGFloat = -20
                    while y < size.height + 40 {
                        x = -20 + (Int(y / spacing) % 2 == 0 ? 0 : spacing / 2)
                        while x < size.width + 40 {
                            var pawContext = context
                            pawContext.opacity = 0.04
                            pawContext.draw(pawprint, at: CGPoint(x: x, y: y))
                            x += spacing
                        }
                        y += spacing * 0.85
                    }
                } symbols: {
                    Image(systemName: "pawprint.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(colorScheme == .dark ? Color.white : Color.brown)
                        .tag("pawprint")
                }
            }
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                // 頁面內容
                TabView(selection: $currentPage) {
                    ForEach(pages.indices, id: \.self) { index in
                        pageView(pages[index])
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                // 自訂指示器
                customPageIndicator
                    .padding(.top, 8)

                Spacer()

                // Keep actions and legal links visible while the page content changes.
                Button {
                    Haptics.medium()
                    hasSeenOnboarding = true
                } label: {
                    HStack(spacing: 8) {
                        Text("開始使用")
                            .font(.headline.weight(.bold))
                        Image(systemName: "arrow.right")
                            .font(.headline.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(
                        LinearGradient(
                            colors: [ctaTint, Color(red: 0.76, green: 0.40, blue: 0.06)],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .shadow(color: ctaTint.opacity(0.32), radius: 12, y: 6)
                }
                .buttonStyle(.appCard)
                .padding(.horizontal, 32)
                .accessibilityIdentifier("onboarding-start")
                .padding(.bottom, 12)

                // 服務條款 + 私隱政策
                legalFooter
                    .padding(.horizontal, 32)
                    .padding(.bottom, 32)
            }
        }
        .onAppear {
            updateBreathing()
        }
        .onChange(of: reduceMotion) { _, _ in
            updateBreathing()
        }
        .onChange(of: currentPage) { _, _ in
            Haptics.selection()
        }
    }

    private func updateBreathing() {
        guard !reduceMotion else {
            isBreathing = false
            return
        }
        isBreathing = false
        withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) {
            isBreathing = true
        }
    }

    // MARK: - 單頁內容

    private func pageView(_ page: OnboardingPage) -> some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer()

                    // 插畫：雙層 SF Symbols 組合
                    if !dynamicTypeSize.isAccessibilitySize {
                        ZStack {
                            // 柔光暈輪
                            Circle()
                                .fill(
                                    RadialGradient(
                                        colors: [page.tint.opacity(0.22), page.tint.opacity(0)],
                                        center: .center,
                                        startRadius: 20,
                                        endRadius: 110
                                    )
                                )
                                .frame(width: 220, height: 220)
                                .scaleEffect(isBreathing && !reduceMotion ? 1.05 : 0.98)

                            // 大背景圈
                            Circle()
                                .fill(page.tint.opacity(0.10))
                                .frame(width: 176, height: 176)

                            Circle()
                                .stroke(page.tint.opacity(0.24), lineWidth: 2)
                                .frame(width: 156, height: 156)
                                .scaleEffect(isBreathing && !reduceMotion ? 1.04 : 1.0)

                            // 主 icon
                            Group {
                                if reduceMotion {
                                    Image(systemName: page.icon)
                                        .font(.system(size: 52, weight: .medium))
                                        .foregroundStyle(page.tint)
                                } else {
                                    Image(systemName: page.icon)
                                        .font(.system(size: 52, weight: .medium))
                                        .foregroundStyle(page.tint)
                                        .symbolEffect(
                                            .bounce, options: .speed(0.6), value: currentPage)
                                }
                            }
                            .offset(x: -16, y: -8)

                            // 輔助小 icon
                            Group {
                                if reduceMotion {
                                    Image(systemName: page.accentIcon)
                                        .font(.system(size: 28, weight: .semibold))
                                        .foregroundStyle(page.tint.opacity(0.7))
                                } else {
                                    Image(systemName: page.accentIcon)
                                        .font(.system(size: 28, weight: .semibold))
                                        .foregroundStyle(page.tint.opacity(0.7))
                                        .symbolEffect(
                                            .bounce, options: .speed(0.4), value: currentPage)
                                }
                            }
                            .offset(x: 28, y: 22)
                        }
                        .padding(.bottom, 48)
                        .accessibilityHidden(true)
                    }

                    // Native paging moves the content; text never waits for an entrance timer.
                    Text(page.title)
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(colorScheme == .dark ? Color.primary : Color(red: 0.22, green: 0.18, blue: 0.12))
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 16)
                        .fixedSize(horizontal: false, vertical: true)

                    // 副標題
                    Text(page.subtitle)
                        .font(.title3)
                        .foregroundStyle(colorScheme == .dark ? Color.secondary : Color(red: 0.42, green: 0.38, blue: 0.32))
                        .multilineTextAlignment(.center)
                        .lineSpacing(6)
                        .padding(.horizontal, 40)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer()
                    Spacer()
                }
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - 服務條款 + 私隱政策

    private var legalFooter: some View {
        VStack(spacing: 2) {
            Text("繼續即代表你同意我們的")
                .font(.caption2)
                .foregroundStyle(colorScheme == .dark ? Color.secondary : Color(red: 0.5, green: 0.46, blue: 0.40))

            HStack(spacing: 4) {
                Link("服務條款", destination: URL(string: "https://vetmap-app.web.app/tos")!)
                    .font(.caption2.weight(.semibold))
                    .tint(linkTint)

                Text("與")
                    .font(.caption2)
                    .foregroundStyle(colorScheme == .dark ? Color.secondary : Color(red: 0.5, green: 0.46, blue: 0.40))

                Link("私隱政策", destination: URL(string: "https://vetmap-app.web.app")!)
                    .font(.caption2.weight(.semibold))
                    .tint(linkTint)
            }
        }
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .combine)
    }

    // MARK: - 自訂頁面指示器

    private var customPageIndicator: some View {
        HStack(spacing: 10) {
            ForEach(pages.indices, id: \.self) { index in
                Button {
                    Haptics.selection()
                    withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                        currentPage = index
                    }
                } label: {
                    ZStack {
                        if currentPage == index {
                            // 當前頁：藥丸形 + 填滿色
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(warmAmber)
                                .matchedGeometryEffect(id: "activePageIndicator", in: indicatorNamespace)
                                .frame(width: 24, height: 8)
                                .shadow(color: warmAmber.opacity(0.4), radius: 4, y: 2)
                        } else {
                            // 非當前頁：小圓點
                            Circle()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.24) : Color.brown.opacity(0.2))
                                .frame(width: 8, height: 8)
                        }
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("頁面 \(index + 1) / \(pages.count)")
                .accessibilityIdentifier("onboarding-page-\(index)")
                .accessibilityAddTraits(currentPage == index ? .isSelected : [])
            }
        }
        .accessibilityLabel("頁面 \(currentPage + 1) / \(pages.count)")
        .appMotion(value: currentPage)
    }

}

#Preview {
    OnboardingView()
}
