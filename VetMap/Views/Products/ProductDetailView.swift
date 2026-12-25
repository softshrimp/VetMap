import SwiftUI

struct ProductDetailView: View {
    let product: PetProduct
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                imagePlaceholder

                VStack(alignment: .leading, spacing: 12) {
                    Text(product.name)
                        .font(.title3.weight(.bold))
                        .textSelection(.enabled)

                    if let formattedPrice = productFormattedPrice(product) {
                        Text(formattedPrice)
                            .font(.subheadline.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                AppTheme.primary.opacity(colorScheme == .dark ? 0.24 : 0.11),
                                in: Capsule()
                            )
                    }

                    if !product.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(product.description)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    }

                    tagsSection
                }
                .padding(.horizontal, 16)

                if let officialURL = product.affiliateURL {
                    officialLinkButton(officialURL)
                        .padding(.horizontal, 16)
                }

                Text("最新詳情以服務供應商官方資料為準。")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 36)
            }
        }
        .safeAreaPadding(.bottom, 8)
        .organicBackground()
        .navigationTitle("服務詳情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let officialURL = product.affiliateURL {
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: officialURL, message: Text("VetMap - \(product.name)")) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("分享服務連結")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                CatalogFavoriteButton(itemID: product.id, kind: .service)
            }
        }
    }

    private var imagePlaceholder: some View {
        ProductVisualMedia(
            url: product.imageURL,
            category: product.category,
            cornerRadius: AppTheme.cardRadius
        )
        .frame(height: 220)
        .appCard()
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private var tagsSection: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Text(product.category)
                    .appChip(tint: categoryColor, isFilled: true)

                ForEach(product.tags, id: \.self) { tag in
                    Text(tag)
                        .appChip(tint: AppTheme.accent, isFilled: false)
                }
            }
        }
    }

    private func officialLinkButton(_ url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 8) {
                Image(systemName: "globe")
                Text("查看官方資料")
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
            }
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.appCard)
        .simultaneousGesture(
            TapGesture().onEnded {
                Haptics.light()
            }
        )
    }

    private var categoryColor: Color {
        serviceCategoryColor(for: product.category)
    }
}

#Preview {
    NavigationStack {
        ProductDetailView(
            product: PetProduct(
                id: "preview",
                name: "香港寵物美容服務",
                description: "提供寵物美容及護理服務。",
                category: "美容",
                price: .zero,
                currency: "HKD",
                clinicId: nil,
                affiliateURL: URL(string: "https://example.com"),
                imageURL: nil,
                tags: ["寵物美容"],
                createdAt: Date()
            )
        )
    }
}
