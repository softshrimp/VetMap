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
    @Environment(\.colorScheme) private var colorScheme
    @Environment(TabBarCollapseController.self) private var tabBarController: TabBarCollapseController?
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

    private var hasActiveFilter: Bool {
        !searchText.isEmpty || viewModel.selectedCategory != "全部"
    }

    @ViewBuilder
    private var emptySearchState: some View {
        if hasActiveFilter {
            EmptyStateView(
                icon: "magnifyingglass",
                title: "找不到相關服務",
                subtitle: "嘗試調整搜尋關鍵字或分類篩選。",
                actionIcon: "xmark.circle",
                action: (
                    label: "清除篩選",
                    action: {
                        searchText = ""
                        viewModel.selectedCategory = "全部"
                    }
                )
            )
        } else {
            EmptyStateView(
                icon: "magnifyingglass",
                title: "找不到相關服務",
                subtitle: "目前未有符合條件的寵物服務。"
            )
        }
    }

    var body: some View {
        ScrollView {
            CategoryFilterRow(selected: $viewModel.selectedCategory)
            let isDark = colorScheme == .dark
            let resetTint = isDark ? AppTheme.primaryDarkText : AppTheme.primary
            HStack(spacing: 8) {
                Text("共 \(displayedProducts.count) 項服務")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("service-result-count")
                    .foregroundStyle(.secondary)
                    .appSnappyMotion(value: displayedProducts.count)

                Spacer(minLength: 4)

                if hasActiveFilter {
                    Button {
                        Haptics.light()
                        withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                            searchText = ""
                            viewModel.selectedCategory = "全部"
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.caption2.weight(.bold))
                            Text("重設")
                                .font(.caption.weight(.semibold))
                        }
                        .foregroundStyle(resetTint)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(AppTheme.primary.opacity(isDark ? 0.24 : 0.11), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("重設服務篩選")
                    .appPop()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
            .appSnappyMotion(value: hasActiveFilter)

            Group {
                if displayedProducts.isEmpty {
                    emptySearchState
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .appReveal()
                        .accessibilityIdentifier("service-search-empty")
                } else {
                    productResults
                }
            }
            .appSnappyMotion(value: displayedProducts.map(\.id))
            .appSnappyMotion(value: viewMode)
        }
        .scrollDismissesKeyboard(.interactively)
        .trackFloatingTabBarScroll(tabBarController)
        .refreshable {
            await viewModel.loadProducts()
        }
        .organicBackground()
        .searchable(text: $searchText, prompt: "搜尋寵物服務")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    Haptics.selection()
                    withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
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
                    .appListRow()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
            .appReveal()

        case .grid:
            LazyVGrid(columns: gridColumns, spacing: 12) {
                ForEach(displayedProducts) { product in
                    productNavigationLink(for: product) {
                        ProductCardView(product: product)
                    }
                    .appListRow()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
            .appReveal()

        case .detail:
            LazyVStack(spacing: 12) {
                ForEach(displayedProducts) { product in
                    productNavigationLink(for: product) {
                        ProductDetailCard(product: product)
                    }
                    .appListRow()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
            .appReveal()
        }
    }

    @ViewBuilder
    private func productNavigationLink<Label: View>(
        for product: PetProduct, @ViewBuilder label: () -> Label
    ) -> some View {
        if horizontalSizeClass == .regular {
            Button {
                Haptics.light()
                productForSheet = product
            } label: {
                label()
            }
            .buttonStyle(.appCard)
        } else {
            NavigationLink {
                ProductDetailView(product: product)
            } label: {
                label()
            }
            .buttonStyle(.appCard)
        }
    }
}

// MARK: - Category filter chips

private struct CategoryFilterRow: View {
    @Binding var selected: String
    @Namespace private var categoryNamespace
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        let unselectedText = AppTheme.chipForeground(for: AppTheme.accent, colorScheme: colorScheme)

        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(ProductViewModel.categories, id: \.self) { category in
                    let isSelected = selected == category
                    Button {
                        Haptics.selection()
                        withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                            selected = category
                        }
                    } label: {
                        Text(category)
                            .font(.subheadline.weight(isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .foregroundStyle(isSelected ? Color.white : unselectedText)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(AppTheme.primary)
                                        .matchedGeometryEffect(id: "activeCategoryPill", in: categoryNamespace)
                                        .shadow(color: AppTheme.primary.opacity(0.24), radius: 5, y: 2)
                                } else {
                                    Capsule()
                                        .fill(AppTheme.accent.opacity(isDark ? 0.24 : 0.11))
                                        .overlay(
                                            Capsule()
                                                .stroke(unselectedText.opacity(isDark ? 0.30 : 0), lineWidth: isDark ? 0.75 : 0)
                                        )
                                }
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 6)
    }
}

// MARK: - Grid mode card (default)

private struct ProductCardView: View {
    let product: PetProduct
    @ObservedObject private var auth = AuthViewModel.shared
    @ObservedObject private var favorites = CatalogFavoritesStore.shared
    @Environment(\.colorScheme) private var colorScheme

    private var isSaved: Bool {
        auth.authState == .signedIn && favorites.contains(product.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            productImage
                .aspectRatio(1, contentMode: .fit)
                .overlay(alignment: .topTrailing) {
                    if isSaved {
                        Image(systemName: "heart.fill")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.red)
                            .padding(6)
                            .background(.ultraThinMaterial, in: Circle())
                            .padding(6)
                            .appPop()
                            .accessibilityLabel("已收藏")
                    }
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .frame(minHeight: 38, alignment: .topLeading)

                HStack(spacing: 6) {
                    Text(product.category)
                        .appChip(tint: serviceCategoryColor(for: product.category), isFilled: false)

                    if let formattedPrice = productFormattedPrice(product) {
                        Spacer(minLength: 2)
                        Text(formattedPrice)
                            .font(.caption2.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .appCard()
    }

    private var productImage: some View {
        ProductVisualMedia(
            url: product.imageURL,
            category: product.category,
            cornerRadius: AppTheme.compactRadius
        )
    }
}

// MARK: - List mode: horizontal row

private struct ProductListRowView: View {
    let product: PetProduct
    @ObservedObject private var auth = AuthViewModel.shared
    @ObservedObject private var favorites = CatalogFavoritesStore.shared
    @Environment(\.colorScheme) private var colorScheme

    private var isSaved: Bool {
        auth.authState == .signedIn && favorites.contains(product.id)
    }

    var body: some View {
        HStack(spacing: 12) {
            ProductVisualMedia(
                url: product.imageURL,
                category: product.category,
                cornerRadius: AppTheme.compactRadius,
                isCompact: true
            )
            .frame(width: 56, height: 56)
            .clipped()

            VStack(alignment: .leading, spacing: 4) {
                Text(product.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text(product.category)
                        .appChip(tint: serviceCategoryColor(for: product.category), isFilled: false)
                    if let formattedPrice = productFormattedPrice(product) {
                        Text(formattedPrice)
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                            .lineLimit(1)
                    }
                }
            }

            Spacer(minLength: 4)

            if isSaved {
                Image(systemName: "heart.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .accessibilityLabel("已收藏")
            }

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
            ProductVisualMedia(
                url: product.imageURL,
                category: product.category,
                cornerRadius: 0
            )
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .clipped()

            VStack(alignment: .leading, spacing: 6) {
                Text(product.name)
                    .font(.headline.weight(.semibold))
                    .lineLimit(2)
                Text(product.category)
                    .appChip(tint: serviceCategoryColor(for: product.category), isFilled: false)
            }
            .padding(12)
        }
        .appCard()
        .clipped()
    }
}

// MARK: - Shared visual media & category helpers

struct ProductVisualMedia: View {
    let url: URL?
    let category: String
    var cornerRadius: CGFloat = AppTheme.cardRadius
    var isCompact = false

    var body: some View {
        if let url {
            KingfisherImage(
                url: url,
                placeholder: .pawprint,
                contentMode: .fill,
                cornerRadius: cornerRadius,
                showsCardBorder: false
            )
        } else {
            ServiceCategoryArtwork(category: category, isCompact: isCompact)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

struct ServiceCategoryArtwork: View {
    let category: String
    var isCompact = false
    @Environment(\.colorScheme) private var colorScheme

    private var style: (color: Color, icon: String, accent: String) {
        switch category {
        case "美容":
            return (serviceCategoryColor(for: category), "scissors", "sparkles")
        case "善終":
            return (serviceCategoryColor(for: category), "heart.circle.fill", "sparkle")
        case "食品":
            return (serviceCategoryColor(for: category), "fork.knife.circle.fill", "leaf.fill")
        case "用品":
            return (serviceCategoryColor(for: category), "shippingbox.fill", "pawprint.fill")
        case "玩具":
            return (serviceCategoryColor(for: category), "tennisball.fill", "star.fill")
        case "保健":
            return (serviceCategoryColor(for: category), "cross.case.fill", "heart.fill")
        case "藥品":
            return (serviceCategoryColor(for: category), "pills.fill", "cross.fill")
        default:
            return (serviceCategoryColor(for: category), "pawprint.fill", "sparkles")
        }
    }

    var body: some View {
        let theme = style
        ZStack {
            LinearGradient(
                colors: [
                    theme.color.opacity(colorScheme == .dark ? 0.28 : 0.16),
                    theme.color.opacity(colorScheme == .dark ? 0.12 : 0.05)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if !isCompact {
                Circle()
                    .stroke(theme.color.opacity(colorScheme == .dark ? 0.22 : 0.14), lineWidth: 1.5)
                    .frame(width: 96, height: 96)

                Image(systemName: theme.accent)
                    .font(.system(size: 62, weight: .semibold))
                    .foregroundStyle(theme.color.opacity(colorScheme == .dark ? 0.14 : 0.09))
                    .rotationEffect(.degrees(-12))
                    .offset(x: 42, y: 28)

                Circle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        Circle()
                            .stroke(theme.color.opacity(0.28), lineWidth: 1)
                    )
                    .frame(width: 60, height: 60)
                    .shadow(color: theme.color.opacity(0.14), radius: 8, y: 3)
            }

            Image(systemName: theme.icon)
                .font(.system(size: isCompact ? 22 : 26, weight: .semibold))
                .foregroundStyle(theme.color)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .accessibilityHidden(true)
    }
}

func productFormattedPrice(_ product: PetProduct) -> String? {
    guard product.price > 0 else { return nil }
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 0
    let number = NSDecimalNumber(decimal: product.price)
    guard let formatted = formatter.string(from: number) else { return nil }
    let currency = product.currency.trimmingCharacters(in: .whitespacesAndNewlines)
    return currency.isEmpty ? formatted : "\(currency) \(formatted)"
}

func serviceCategoryColor(for category: String) -> Color {
    switch category {
    case "美容": return Color(red: 0.16, green: 0.56, blue: 0.58)
    case "善終": return Color(red: 0.45, green: 0.42, blue: 0.64)
    case "食品": return Color(red: 0.24, green: 0.52, blue: 0.36)
    case "用品": return Color(red: 0.72, green: 0.40, blue: 0.18)
    case "玩具": return Color(red: 0.85, green: 0.52, blue: 0.16)
    case "保健": return Color(red: 0.22, green: 0.56, blue: 0.46)
    case "藥品": return Color(red: 0.28, green: 0.46, blue: 0.70)
    default: return AppTheme.accent
    }
}

#Preview {
    NavigationStack {
        ProductListView(viewModel: ProductViewModel())
    }
}
