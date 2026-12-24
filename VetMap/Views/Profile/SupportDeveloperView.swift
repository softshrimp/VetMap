import SwiftUI

struct SupportDeveloperView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel = SupportDeveloperViewModel()

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Label("請開發團隊飲杯嘢", systemImage: "cup.and.saucer.fill")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(AppTheme.primaryInk)

                    Text("一次性支持 VetMap 核實香港診所資料、更新營業時間同持續維護地圖。")
                    Text("這不是訂閱，沒有自動續期，亦不會解鎖永久會員資格。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            Section("一次性支持") {
                if viewModel.isLoading {
                    PawTrailLoader("正在載入支持選項…")
                        .frame(maxWidth: .infinity, minHeight: 88)
                } else {
                    ForEach(viewModel.supportOptions) { option in
                        Button {
                            Task { await viewModel.purchase(productID: option.id) }
                        } label: {
                            supportOptionLayout {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(option.title)
                                        .font(.headline)
                                    Text(option.description)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                }
                                if !dynamicTypeSize.isAccessibilitySize {
                                    Spacer(minLength: 12)
                                }
                                if viewModel.purchasingProductID == option.id {
                                    ProgressView()
                                } else if let price = option.displayPrice {
                                    Text(price)
                                        .font(.headline)
                                        .monospacedDigit()
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(AppTheme.primary.opacity(0.10), in: Capsule())
                                } else {
                                    Text("未能載入")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 4)
                            .appMotion(value: viewModel.purchasingProductID == option.id)
                        }
                        .disabled(viewModel.isPurchasing || option.displayPrice == nil)
                        .accessibilityLabel("\(option.title)，\(option.displayPrice ?? String(localized: "暫時未能載入"))")
                        .accessibilityHint("一次性支持，並非訂閱或自動續期")
                        .appReveal()
                    }

                    if viewModel.displayPrices.isEmpty {
                        Button("重新載入") { Task { await viewModel.load() } }
                            .accessibilityHint("重新向 App Store 載入一次性支持選項")
                    }
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Section { Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(AppTheme.warningInk) }
                    .appReveal()
            }

            if viewModel.purchaseSucceeded {
                Section {
                    HStack(spacing: 14) {
                        PetFace(mood: .happy, size: 52)
                        Text("多謝你支持 VetMap！")
                            .font(.headline)
                    }
                }
                    .appReveal()
            }
        }
        .navigationTitle("支持開發")
        .appMotion(value: viewModel.isLoading)
        .appMotion(value: viewModel.errorMessage)
        .appMotion(value: viewModel.purchaseSucceeded)
        .task { await viewModel.load() }
    }

    private var supportOptionLayout: AnyLayout {
        if dynamicTypeSize.isAccessibilitySize {
            AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
        } else {
            AnyLayout(HStackLayout(spacing: 14))
        }
    }
}
