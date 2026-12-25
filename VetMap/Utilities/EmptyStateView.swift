import SwiftUI

struct EmptyStateView: View {
    let icon: String
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    var actionIcon: String = "arrow.clockwise"
    var action: (label: LocalizedStringKey, action: () -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppTheme.primary.opacity(0.16), AppTheme.primary.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 64)

                Circle()
                    .stroke(AppTheme.primary.opacity(0.24), lineWidth: 1.25)
                    .frame(width: 64, height: 64)

                Image(systemName: icon)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
            }
            .accessibilityHidden(true)

            Text(title)
                .font(.headline)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)

            if let action {
                Button {
                    Haptics.light()
                    action.action()
                } label: {
                    Label(action.label, systemImage: actionIcon)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 44)
                        .background(
                            AppTheme.primary,
                            in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                        )
                        .shadow(color: AppTheme.primary.opacity(0.20), radius: 6, y: 2)
                }
                .buttonStyle(.appCard)
                .padding(.top, 4)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .appCard()
    }
}

extension EmptyStateView {
    static var noResults: EmptyStateView {
        EmptyStateView(
            icon: "magnifyingglass",
            title: "找不到相關結果",
            subtitle: "嘗試調整搜尋條件或篩選器"
        )
    }

    static var noReviews: EmptyStateView {
        EmptyStateView(
            icon: "text.bubble",
            title: "尚無評價",
            subtitle: "成為第一位分享的主人"
        )
    }

    static var noQuotes: EmptyStateView {
        EmptyStateView(
            icon: "doc.text",
            title: "尚無報價記錄",
            subtitle: "分享實際收費，幫其他主人更有預算"
        )
    }

    static var noFavorites: EmptyStateView {
        EmptyStateView(
            icon: "heart",
            title: "尚未收藏任何內容",
            subtitle: "收藏常用診所同服務，隨時快速查看"
        )
    }

    static var locationDisabled: EmptyStateView {
        EmptyStateView(
            icon: "location.slash",
            title: "無法取得位置",
            subtitle: "請在系統設定中允許 VetMap 取用位置權限"
        )
    }
}

#Preview {
    VStack(spacing: 16) {
        EmptyStateView.noResults
        EmptyStateView.noReviews
        EmptyStateView.noFavorites
    }
    .padding()
    .background(AppTheme.screenBackground)
}
