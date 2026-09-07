import SwiftUI

private enum ProductBrowseMode: String, CaseIterable {
    case list, grid, detail

    var next: ProductBrowseMode {
        let all = Self.allCases
        return all[(all.firstIndex(of: self)! + 1) % all.count]
    }

    var icon: String {
        switch self {
        case .list: "list.bullet"
        case .grid: "square.grid.2x2"
        case .detail: "rectangle.stack"
        }
    }

    var label: String {
        switch self {
        case .list: "列表"
        case .grid: "格覽"
        case .detail: "詳細"
        }
    }
}

struct ProductListView: View {
    @Bindable var viewModel: ProductViewModel
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var productForSheet: PetProduct?
    @State private var searchText = ""
    @AppStorage("productViewMode") private var rawViewMode = ProductBrowseMode.grid.rawValue

    private var viewMode: ProductBrowseMode {
        ProductBrowseMode(rawValue: rawViewMode) ?? .grid
    }

    private var displayedProducts: [PetProduct] {
        let products = viewModel.filteredProducts
        guard !searchText.isEmpty else { return products }
        return products.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    private var gridColumns: [GridItem] {
        let count = horizontalSizeClass == .regular ? 3 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 12), count: count)
    }

    var body: some View {
        ScrollView {
            CategoryFilterRow(selected: $viewModel.selectedCategory)
            Text("共 \(displayedProducts.count) 項服務")
                .font(.caption)
                .monospacedDigit()
                .accessibilityIdentifier("service-result-count")
                .foregroundStyle(.secondary)
                .padding(.horizontal, 16)

            Group {
                if displayedProducts.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                        .appReveal()
                        .accessibilityIdentifier("service-search-empty")
                } else {
                    productResults
                }
            }
            .appMotion(value: displayedProducts.map(\.id))
            .appMotion(value: viewMode)
        }
        .organicBackground()
        .searchable(text: $searchText, prompt: "搜尋寵物用品")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
                        rawViewMode = viewMode.next.rawValue
                    }
                } label: {
                    Image(systemName: viewMode.next.icon)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("切換為\(viewMode.next.label)模式")
                .accessibilityIdentifier("service-browse-mode")
            }
        }
        .sheet(item: $productForSheet) { product in
            NavigationStack {
                ProductDetailView(product: product)
            }
        }
    }

    @ViewBuilder
    private var productResults: some View {
        switch viewMode {
        case .list:
            LazyVStack(spacing: 8) {
                ForEach(displayedProducts) { product in
                    productNavigationLink(for: product) {
                        ProductListRowView(product: product)
                    }
                    .appReveal()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .appReveal()

        case .grid:
            LazyVGrid(columns: gridColumns, spacing: 12) {
                ForEach(displayedProducts) { product in
                    productNavigationLink(for: product) {
                        ProductCardView(product: product)
                    }
                    .appReveal()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .appReveal()

        case .detail:
            LazyVStack(spacing: 12) {
                ForEach(displayedProducts) { product in
                    productNavigationLink(for: product) {
                        ProductDetailCard(product: product)
                    }
                    .appReveal()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
            .appReveal()
        }
    }

    @ViewBuilder
    private func productNavigationLink<Label: View>(
        for product: PetProduct, @ViewBuilder label: () -> Label
    ) -> some View {
        if horizontalSizeClass == .regular {
            Button {
                productForSheet = product
            } label: {
                label()
            }
            .buttonStyle(.plain)
        } else {
            NavigationLink {
                ProductDetailView(product: product)
            } label: {
                label()
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Category filter chips

private struct CategoryFilterRow: View {
    @Binding var selected: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ProductViewModel.categories, id: \.self) { category in
                    Button {
                        selected = category
                    } label: {
                        Text(category)
                            .appChip(
                                tint: selected == category ? AppTheme.primary : AppTheme.accent,
                                isFilled: selected == category
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 12)
        .appMotion(value: selected)
    }
}

// MARK: - Grid mode card (default)

private struct ProductCardView: View {
    let product: PetProduct

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            productImage
                .aspectRatio(1, contentMode: .fit)

            VStack(alignment: .leading, spacing: 4) {
                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)

                Text(product.category)
                    .appChip(tint: categoryColor(for: product.category), isFilled: false)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        .appCard()
    }

    private var productImage: some View {
        KingfisherImage(
            url: product.imageURL,
            placeholder: .pawprint,
            contentMode: .fill,
            cornerRadius: AppTheme.compactRadius,
            showsCardBorder: false
        )
    }
}

// MARK: - List mode: horizontal row

private struct ProductListRowView: View {
    let product: PetProduct

    var body: some View {
        HStack(spacing: 12) {
            KingfisherImage(
                url: product.imageURL,
                placeholder: .pawprint,
                contentMode: .fill,
                cornerRadius: AppTheme.compactRadius,
                showsCardBorder: false
            )
            .frame(width: 56, height: 56)
            .clipped()

            VStack(alignment: .leading, spacing: 4) {
                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(product.category)
                    .appChip(tint: categoryColor(for: product.category), isFilled: false)
            }

            Spacer(minLength: 4)

            Image(systemName: "chevron.forward")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(10)
        .appCard()
    }
}

// MARK: - Detail mode: full-width large card

private struct ProductDetailCard: View {
    let product: PetProduct

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            KingfisherImage(
                url: product.imageURL,
                placeholder: .pawprint,
                contentMode: .fill,
                cornerRadius: 0,
                showsCardBorder: false
            )
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipped()

            VStack(alignment: .leading, spacing: 6) {
                Text(product.name)
                    .font(.headline.weight(.semibold))
                    .lineLimit(2)
                Text(product.category)
                    .appChip(tint: categoryColor(for: product.category), isFilled: false)
            }
            .padding(12)
        }
        .appCard()
        .clipped()
    }
}

// MARK: - Shared helpers

private func categoryColor(for category: String) -> Color {
    switch category {
    case "食品": return .green
    case "玩具": return .orange
    case "保健": return .purple
    case "藥品": return .red
    default: return AppTheme.accent
    }
}

#Preview {
    NavigationStack {
        ProductListView(viewModel: ProductViewModel())
    }
}
