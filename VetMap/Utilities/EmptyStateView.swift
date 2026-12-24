import SwiftUI

/// 所有空白、搵唔到、出錯狀態共用一個表達：小動物的表情說明發生咩事，文字說明下一步。
struct PetStateView<Actions: View>: View {
    let mood: PetMood
    let title: LocalizedStringKey
    let message: Text
    let actions: Actions

    init(
        _ mood: PetMood,
        _ title: LocalizedStringKey,
        message: () -> Text,
        @ViewBuilder actions: () -> Actions
    ) {
        self.mood = mood
        self.title = title
        self.message = message()
        self.actions = actions()
    }

    var body: some View {
        VStack(spacing: 10) {
            PetFace(mood: mood, tint: mood == .alert ? AppTheme.warningInk : AppTheme.primaryInk)
                .padding(.bottom, 6)

            Text(title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            message
                .font(.subheadline)
                .foregroundStyle(.secondary)

            actions
                .padding(.top, 8)
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}

extension PetStateView where Actions == EmptyView {
    init(_ mood: PetMood, _ title: LocalizedStringKey, message: () -> Text) {
        self.init(mood, title, message: message) { EmptyView() }
    }
}

/// 帶單一建議動作的常用版本。
struct EmptyStateView: View {
    var mood: PetMood = .sleeping
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    var action: (label: LocalizedStringKey, action: () -> Void)?

    var body: some View {
        PetStateView(mood, title) {
            Text(subtitle)
        } actions: {
            if let action {
                Button(action.label, action: action.action)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .tint(AppTheme.primary)
            }
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        EmptyStateView(
            mood: .searching,
            title: "找不到相關結果",
            subtitle: "嘗試調整搜尋條件或篩選器"
        )
        EmptyStateView(title: "尚無評價", subtitle: "成為第一個分享的吧！")
    }
    .background(AppTheme.screenBackground)
}
