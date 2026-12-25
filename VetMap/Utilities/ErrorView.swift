import SwiftUI

struct ErrorBanner: View {
    let icon: String
    let message: String
    var tint: Color = AppTheme.warning
    var onDismiss: (() -> Void)?

    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(tint)

            Text(message)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .lineLimit(3)

            Spacer(minLength: 8)

            if let onDismiss {
                Button {
                    Haptics.light()
                    withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
                        onDismiss()
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .accessibilityLabel("關閉")
            }
        }
        .padding(12)
        .appCard(fill: tint.opacity(0.11), stroke: tint.opacity(0.24))
        .appReveal()
    }
}

struct ErrorRetryView: View {
    let icon: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var retryLabel: LocalizedStringKey = "重試"
    var onRetry: (() -> Void)?

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [AppTheme.warning.opacity(0.18), AppTheme.warning.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 80, height: 80)

                Circle()
                    .stroke(AppTheme.warning.opacity(0.26), lineWidth: 1.25)
                    .frame(width: 80, height: 80)

                Image(systemName: icon)
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(AppTheme.warning)
            }
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(title)
                    .font(.headline)

                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if let onRetry {
                Button {
                    Haptics.light()
                    onRetry()
                } label: {
                    Label(retryLabel, systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: 180, minHeight: 44)
                        .background(
                            AppTheme.primary,
                            in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                        )
                        .shadow(color: AppTheme.primary.opacity(0.20), radius: 6, y: 2)
                }
                .buttonStyle(.appCard)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .organicBackground()
    }
}

struct NetworkErrorView: View {
    var onRetry: (() -> Void)?

    var body: some View {
        ErrorRetryView(
            icon: "wifi.slash",
            title: "網絡連線異常",
            message: "請檢查你的網絡連線後再試。",
            retryLabel: "檢查連線",
            onRetry: onRetry
        )
    }
}

#Preview {
    VStack(spacing: 0) {
        ErrorBanner(
            icon: "externaldrive.badge.exclamationmark",
            message: "診所已加入目前列表，但暫時無法儲存到本機。",
            onDismiss: {}
        )
        .padding(.horizontal, 16)
        .padding(.top, 60)

        Spacer()

        ErrorRetryView(
            icon: "exclamationmark.triangle.fill",
            title: "發生錯誤",
            message: "無法載入診所資料，請稍後再試。",
            onRetry: {}
        )

        Spacer()

        NetworkErrorView(onRetry: {})
    }
    .background(AppTheme.screenBackground)
}
