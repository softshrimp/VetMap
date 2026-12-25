import SwiftUI

struct ProductsTab: View {
    @State private var productViewModel = ProductViewModel()
    @State private var insuranceViewModel = InsuranceViewModel()
    @State private var selectedSegment: Segment = .products

    enum Segment: String, CaseIterable {
        case products = "服務"
        case insurance = "保險"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("分類", selection: $selectedSegment) {
                    ForEach(Segment.allCases, id: \.self) { segment in
                        Text(segment.rawValue).tag(segment)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)

                Group {
                    switch selectedSegment {
                    case .products:
                        productContent
                            .appSnappyMotion(value: productContentState)
                    case .insurance:
                        InsuranceListView(viewModel: insuranceViewModel)
                            .appReveal()
                    }
                }
                .appSnappyMotion(value: selectedSegment)
            }
            .organicBackground()
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.large)
            .onChange(of: selectedSegment) { _, _ in
                Haptics.selection()
            }
            .task {
                await productViewModel.loadProducts()
                await insuranceViewModel.loadPlans()
            }
        }
    }

    @ViewBuilder
    private var productContent: some View {
        if productViewModel.isLoading && productViewModel.products.isEmpty {
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(0..<3, id: \.self) { _ in
                        ShimmerRow()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .accessibilityLabel("載入香港服務目錄…")
            .appReveal()
        } else if let errorMessage = productViewModel.errorMessage,
                  productViewModel.products.isEmpty {
            ScrollView {
                EmptyStateView(
                    icon: "wifi.exclamationmark",
                    title: "未能載入服務目錄",
                    subtitle: LocalizedStringKey(errorMessage),
                    action: (
                        label: "重試",
                        action: {
                            Task { await productViewModel.loadProducts() }
                        }
                    )
                )
                .padding(16)
                .padding(.bottom, 24)
            }
            .appReveal()
        } else if productViewModel.products.isEmpty {
            ScrollView {
                EmptyStateView(
                    icon: "storefront",
                    title: "暫未有服務資料",
                    subtitle: "經審核的香港寵物服務將會顯示在此。"
                )
                .padding(16)
                .padding(.bottom, 24)
            }
            .appReveal()
        } else {
            ProductListView(viewModel: productViewModel)
                .appReveal()
        }
    }

    private var productContentState: CatalogContentState {
        if productViewModel.isLoading && productViewModel.products.isEmpty {
            return .loading
        }
        if productViewModel.errorMessage != nil && productViewModel.products.isEmpty {
            return .error
        }
        if productViewModel.products.isEmpty {
            return .empty
        }
        return .results(
            category: productViewModel.selectedCategory,
            ids: productViewModel.filteredProducts.map(\.id)
        )
    }

    private enum CatalogContentState: Equatable {
        case loading
        case error
        case empty
        case results(category: String, ids: [String])
    }

    private var navigationTitle: String {
        switch selectedSegment {
        case .products:
            productViewModel.products.isEmpty
                ? "寵物服務"
                : "寵物服務 (\(productViewModel.products.count))"
        case .insurance:
            insuranceViewModel.plans.isEmpty
                ? "寵物保險"
                : "寵物保險 (\(insuranceViewModel.plans.count))"
        }
    }
}

#Preview {
    ProductsTab()
}
