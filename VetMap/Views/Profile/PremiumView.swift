import StoreKit
import SwiftUI

/// 價錢只會嚟自 App Store；載入唔到就講明，唔會顯示估計價錢。
struct PremiumView: View {
    @State private var viewModel = PremiumViewModel()
    @State private var chosenPlan: PremiumPlan = .yearly
    @State private var isLoadingProducts = true

    private static let features: [(icon: String, text: LocalizedStringKey)] = [
        ("map.fill", "香港獸醫診所地圖與社群"),
        ("magnifyingglass", "無限量診所搜尋及篩選"),
        ("bubble.left.and.text.bubble.right.fill", "社群報價及評論完整存取"),
        ("eye.slash.fill", "無廣告瀏覽體驗"),
        ("book.fill", "每月獨家毛孩照護內容"),
        ("headphones", "優先客戶支援")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                header
                featureList
                planSection
                restoreButton
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 24)
        }
        .background(AppTheme.screenBackground)
        .navigationTitle("Premium")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadProducts() }
        .alert("購買成功", isPresented: $viewModel.purchaseSuccess) {
            Button("完成", role: .cancel) {}
        } message: {
            Text("你已成功升級為 Premium 會員，盡情使用所有功能吧！")
        }
        .alert("購買失敗", isPresented: .init(
            get: { viewModel.purchaseError != nil },
            set: { if !$0 { viewModel.purchaseError = nil } }
        )) {
            Button("確定", role: .cancel) { viewModel.purchaseError = nil }
        } message: {
            Text(viewModel.purchaseError ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 8) {
            PetFace(mood: .happy, size: 96)
                .padding(.bottom, 8)

            Text("VetMap Premium")
                .font(.title.weight(.bold))

            Text("解鎖完整功能，為毛孩搵到最好嘅照顧")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    // MARK: - Features

    private var featureList: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Premium 會員權益")
                .font(.headline)

            ForEach(Self.features, id: \.icon) { feature in
                Label {
                    Text(feature.text)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: feature.icon)
                        .foregroundStyle(AppTheme.primaryInk)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    // MARK: - Plans

    private var planSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("選擇方案")
                .font(.headline)

            if isLoadingProducts {
                PawTrailLoader("載入中…")
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else if viewModel.products.isEmpty {
                StatusBanner(
                    message: String(localized: "未能載入 App Store 價錢，請稍後再試。"),
                    systemImage: "exclamationmark.triangle.fill"
                )
                Button("重新載入") {
                    Task { await loadProducts() }
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .foregroundStyle(AppTheme.primaryInk)
            } else {
                ForEach(PremiumPlan.allCases.reversed(), id: \.self) { plan in
                    if let product = viewModel.product(for: plan) {
                        planRow(plan, product: product)
                    }
                }
                subscribeButton

                Text("訂閱會自動續期，你可以隨時喺 App Store 取消。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
            }
        }
        .appMotion(value: isLoadingProducts)
    }

    private func planRow(_ plan: PremiumPlan, product: Product) -> some View {
        let isChosen = chosenPlan == plan
        return Button {
            chosenPlan = plan
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isChosen ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChosen ? AppTheme.primaryInk : Color.secondary)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(plan == .yearly ? "年費計劃" : "月費計劃")
                        .font(.subheadline.weight(.semibold))
                    if plan == .yearly, let yearlySaving {
                        Text("省 \(yearlySaving)%")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.primaryInk)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(product.displayPrice)
                        .font(.headline)
                        .monospacedDigit()
                    Text(plan == .yearly ? "/ 年" : "/ 月")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .foregroundStyle(.primary)
            .padding(16)
            .appCard(
                fill: AppTheme.card,
                stroke: isChosen ? AppTheme.primaryInk.opacity(0.75) : .clear
            )
        }
        .buttonStyle(PressableCardStyle())
        .disabled(viewModel.isPurchasing)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .appMotion(value: isChosen)
    }

    /// 由真實價錢計出嚟，唔寫死。
    private var yearlySaving: Int? {
        guard let monthly = viewModel.product(for: .monthly),
              let yearly = viewModel.product(for: .yearly),
              monthly.price > .zero
        else { return nil }
        let ratio = NSDecimalNumber(decimal: yearly.price / (monthly.price * 12)).doubleValue
        let percent = Int(((1 - ratio) * 100).rounded(.down))
        return percent > 0 ? percent : nil
    }

    private var subscribeButton: some View {
        Button {
            Analytics.premiumPurchaseStarted(chosenPlan == .yearly ? "yearly" : "monthly")
            Task { await viewModel.purchase(chosenPlan) }
        } label: {
            if viewModel.isPurchasing {
                ProgressView()
            } else {
                Text("訂閱")
            }
        }
        .buttonStyle(PrimaryActionStyle())
        .disabled(viewModel.isPurchasing || viewModel.product(for: chosenPlan) == nil)
    }

    private var restoreButton: some View {
        Button("恢復購買") {
            Task { await viewModel.restore() }
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .frame(minHeight: 44)
        .disabled(viewModel.isPurchasing)
    }

    private func loadProducts() async {
        isLoadingProducts = true
        await viewModel.loadProducts()
        await viewModel.checkEntitlement()
        isLoadingProducts = false
    }
}

#Preview {
    NavigationStack {
        PremiumView()
    }
}
