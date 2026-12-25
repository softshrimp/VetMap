import SwiftUI

struct SupportDeveloperView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var viewModel = SupportDeveloperViewModel()

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(AppTheme.primary.opacity(0.12))
                                .frame(width: 46, height: 46)
                            Image(systemName: "cup.and.saucer.fill")
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(AppTheme.primary)
                        }
                        .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 2) {
                            Text("請開發團隊飲杯嘢")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(AppTheme.primary)
                            Text("一次性支持，非自動續期")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Text("一次性支持 VetMap 核實香港診所資料、更新營業時間同持續維護地圖。")
                    Text("這不是訂閱，沒有自動續期，亦不會解鎖永久會員資格。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 6)
            }

            Section("一次性支持") {
                if viewModel.isLoading {
                    VStack(spacing: 10) {
                        ShimmerRow()
                        ShimmerRow()
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                    .accessibilityLabel("正在載入支持選項…")
                } else {
                    ForEach(Array(viewModel.supportOptions.enumerated()), id: \.element.id) { index, option in
                        Button {
                            Haptics.light()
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
                                        .foregroundStyle(AppTheme.primary)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(AppTheme.primary.opacity(0.11), in: Capsule())
                                } else {
                                    Text("未能載入")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .contentShape(Rectangle())
                            .padding(.vertical, 4)
                            .appSnappyMotion(value: viewModel.purchasingProductID == option.id)
                        }
                        .disabled(viewModel.isPurchasing || option.displayPrice == nil)
                        .accessibilityLabel("\(option.title)，\(option.displayPrice ?? "暫時未能載入")")
                        .accessibilityHint("一次性支持，並非訂閱或自動續期")
                        .appStaggeredEntrance(index: index)
                        .appReveal()
                    }

                    if viewModel.displayPrices.isEmpty {
                        Button("重新載入") {
                            Haptics.light()
                            Task { await viewModel.load() }
                        }
                        .accessibilityHint("重新向 App Store 載入一次性支持選項")
                    }
                }
            }

            if let errorMessage = viewModel.errorMessage {
                Section { Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(AppTheme.warning) }
                    .appReveal()
            }

            if viewModel.purchaseSucceeded {
                Section { Label("多謝你支持 VetMap！", systemImage: "heart.fill")
                        .foregroundStyle(AppTheme.primary) }
                    .appReveal()
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .navigationTitle("支持開發")
        .appSnappyMotion(value: viewModel.isLoading)
        .appSnappyMotion(value: viewModel.errorMessage)
        .appSnappyMotion(value: viewModel.purchaseSucceeded)
        .onChange(of: viewModel.purchaseSucceeded) { _, succeeded in
            if succeeded { Haptics.success() }
        }
        .onChange(of: viewModel.errorMessage) { _, error in
            if error != nil { Haptics.warning() }
        }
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
