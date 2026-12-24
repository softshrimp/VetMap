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
        case .list: String(localized: "列表")
        case .grid: String(localized: "格覽")
        case .detail: String(localized: "詳細")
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
        return Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: count)
    }

    var body: some View {
        ScrollView {
            CategoryFilterRow(selected: $viewModel.selectedCategory)
            Text("共 \(displayedProducts.count) 項服務")
                .font(.caption)
                .monospacedDigit()
                .contentTransition(.numericText())
                .appMotion(value: displayedProducts.count)
                .accessibilityIdentifier("service-result-count")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)

            Group {
                if displayedProducts.isEmpty {
                    PetStateView(.searching, "找不到相關結果") {
                        Text("嘗試調整搜尋條件或篩選器")
                    }
                        .appReveal()
                        .accessibilityIdentifier("service-search-empty")
                } else {
                    productResults
                }
            }
            .appMotion(value: displayedProducts.map(\.id))
            .appMotion(value: viewMode)
        }
        .background(AppTheme.screenBackground)
        .searchable(text: $searchText, prompt: "搜尋寵物服務")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
                        rawViewMode = viewMode.next.rawValue
                    }
                } label: {
                    Image(systemName: viewMode.next.icon)
                        .contentTransition(.symbolEffect(.replace))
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
            .buttonStyle(PressableCardStyle())
        } else {
            NavigationLink {
                ProductDetailView(product: product)
            } label: {
                label()
            }
            .buttonStyle(PressableCardStyle())
        }
    }
}

// MARK: - Category filter chips

private struct CategoryFilterRow: View {
    @Binding var selected: String
    @Namespace private var selection

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 2) {
                ForEach(ProductViewModel.categories, id: \.self) { category in
                    Button {
                        selected = category
                    } label: {
                        // 同一粒膠囊滑去新分類，令「由邊去邊」睇得明。
                        Text(LocalizedStringKey(category))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(selected == category ? Color.white : AppTheme.accentInk)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background {
                                if selected == category {
                                    Capsule()
                                        .fill(AppTheme.primary)
                                        .matchedGeometryEffect(id: "category", in: selection)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected == category ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 12)
        .appMotion(value: selected)
    }
}

// MARK: - Items without a photo

/// 冇相就用分類圖示代替，唔留一大格空白。
struct ServiceCategoryBadge: View {
    let category: String
    var size: CGFloat = 48

    private var systemImage: String {
        switch category {
        case "用品": "bag.fill"
        case "美容": "scissors"
        case "善終": "leaf.fill"
        case "食品": "fork.knife"
        case "玩具": "tennisball.fill"
        case "保健": "stethoscope"
        case "藥品": "pills.fill"
        default: "pawprint.fill"
        }
    }

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(AppTheme.accentInk)
            .frame(width: size, height: size)
            .background(
                AppTheme.accentInk.opacity(0.12),
                in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

// MARK: - Grid mode card (default)

private struct ProductCardView: View {
    let product: PetProduct

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if product.imageURL == nil {
                ServiceCategoryBadge(category: product.category)
                    .padding([.top, .horizontal], 12)
            } else {
                productImage
                    .aspectRatio(1, contentMode: .fit)
                    .padding([.top, .horizontal], 10)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)

                Text(LocalizedStringKey(product.category))
                    .appChip(tint: AppTheme.accent)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            if product.imageURL == nil {
                ServiceCategoryBadge(category: product.category, size: 56)
            } else {
                KingfisherImage(
                    url: product.imageURL,
                    placeholder: .pawprint,
                    contentMode: .fill,
                    cornerRadius: AppTheme.compactRadius,
                    showsCardBorder: false
                )
                .frame(width: 56, height: 56)
                .clipped()
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(LocalizedStringKey(product.category))
                    .appChip(tint: AppTheme.accent)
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
            if product.imageURL == nil {
                ServiceCategoryBadge(category: product.category, size: 56)
                    .padding([.top, .horizontal], 12)
            } else {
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
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(product.name)
                    .font(.headline.weight(.semibold))
                    .lineLimit(2)
                Text(LocalizedStringKey(product.category))
                    .appChip(tint: AppTheme.accent)
            }
            .padding(12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .appCard()
    }
}

#Preview {
    NavigationStack {
        ProductListView(viewModel: ProductViewModel())
    }
}
