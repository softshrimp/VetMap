import SwiftUI

/// 頁內提示：由上方落入，只有一種樣式。
struct StatusBanner: View {
    enum Tone {
        case warning
        case confirmation
    }

    let message: String
    let systemImage: String
    var tone: Tone = .warning

    private var ink: Color {
        tone == .warning ? AppTheme.warningInk : AppTheme.primaryInk
    }

    var body: some View {
        Label {
            Text(message)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(ink)
        }
        .font(.footnote.weight(.medium))
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ink.opacity(0.12),
            in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
        )
        .appReveal(.banner)
    }
}

/// 整頁載入失敗。
struct ErrorRetryView: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    var retryLabel: LocalizedStringKey = "重試"
    let onRetry: () -> Void

    var body: some View {
        EmptyStateView(
            mood: .alert,
            title: title,
            subtitle: message,
            action: (retryLabel, onRetry)
        )
    }
}

#Preview {
    VStack {
        StatusBanner(message: "診所已加入目前列表，但暫時無法儲存到本機。", systemImage: "externaldrive.badge.exclamationmark")
        ErrorRetryView(title: "發生錯誤", message: "無法載入診所資料，請稍後再試。", onRetry: {})
    }
    .padding()
    .background(AppTheme.screenBackground)
}
