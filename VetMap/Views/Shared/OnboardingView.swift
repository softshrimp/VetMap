import SwiftUI

struct OnboardingView: View {
    private struct OnboardingPage {
        let story: OnboardingScene.Story
        let title: LocalizedStringKey
        let subtitle: LocalizedStringKey
    }

    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var currentPage = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            story: .care,
            title: "歡迎來到 VetMap",
            subtitle: "搵到最可靠嘅獸醫診所\n為毛孩揀最好嘅照顧"
        ),
        OnboardingPage(
            story: .discover,
            title: "地圖搜尋",
            subtitle: "瀏覽附近診所、睇真實評價\n比較費用、一鍵導航"
        ),
        OnboardingPage(
            story: .share,
            title: "社群分享",
            subtitle: "寫評價、分享報價\n幫其他毛孩家長做明智選擇"
        ),
    ]

    var body: some View {
        ZStack {
            AppTheme.screenBackground.ignoresSafeArea()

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
                    hasSeenOnboarding = true
                } label: {
                    Text("開始使用")
                }
                .buttonStyle(PrimaryActionStyle())
                .padding(.horizontal, 32)
                .accessibilityIdentifier("onboarding-start")
                .padding(.bottom, 12)

                // 服務條款 + 私隱政策
                legalFooter
                    .padding(.horizontal, 32)
                    .padding(.bottom, 32)
            }
        }
    }

    // MARK: - 單頁內容

    private func pageView(_ page: OnboardingPage) -> some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 0) {
                    Spacer()

                    if !dynamicTypeSize.isAccessibilitySize {
                        OnboardingScene(story: page.story, isCurrent: pages[currentPage].story == page.story)
                            .padding(.bottom, 40)
                    }

                    // Native paging moves the content; text never waits for an entrance timer.
                    Text(page.title)
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 16)
                        .fixedSize(horizontal: false, vertical: true)

                    // 副標題
                    Text(page.subtitle)
                        .font(.title3)
                        .foregroundStyle(.secondary)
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
                .foregroundStyle(.secondary)

            HStack(spacing: 4) {
                Link("服務條款", destination: URL(string: "https://vetmap-app.web.app/tos")!)
                    .font(.caption2.weight(.semibold))
                    .tint(AppTheme.primaryInk)

                Text("與")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                Link("私隱政策", destination: URL(string: "https://vetmap-app.web.app")!)
                    .font(.caption2.weight(.semibold))
                    .tint(AppTheme.primaryInk)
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
                    withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
                        currentPage = index
                    }
                } label: {
                    // 同一粒點伸長成膠囊，唔係兩個圖形互換。
                    Capsule()
                        .fill(currentPage == index ? AppTheme.primaryInk : AppTheme.skeleton)
                        .frame(width: currentPage == index ? 26 : 8, height: 8)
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
        .appMotion(.arrive, value: currentPage)
    }

}

#Preview {
    OnboardingView()
}
