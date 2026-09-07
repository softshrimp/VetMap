import SwiftUI

struct ChatListView: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    @ObservedObject private var auth = AuthViewModel.shared
    @ObservedObject private var chat = ChatStore.shared
    @ObservedObject private var moderation = ModerationStore.shared
    @State private var showLogin = false
    /// The only account whose conversation snapshots this view may render.
    /// Keeping this separate from `auth.user` prevents a stale shared store from
    /// briefly appearing while Firebase switches accounts or clears a session.
    @State private var conversationOwnerUserID: String?

    private var currentUserID: String? { auth.user?.uid }

    private var mayShowPrivateConversations: Bool {
        auth.authState == .signedIn
            && currentUserID != nil
            && currentUserID == conversationOwnerUserID
    }

    private var visibleConversations: [ChatConversation] {
        guard mayShowPrivateConversations, let currentUserID else { return [] }
        return chat.conversations.filter { conversation in
            guard let otherID = conversation.otherUserID(for: currentUserID) else { return false }
            return !moderation.blockedUserIDs.contains(otherID)
        }
    }

    /// Conversation rows may enter softly, but never remain onscreen for a
    /// removal animation when a block, sign-out, or account transition clears
    /// private data.
    private var conversationRowTransition: AnyTransition {
        guard !reduceMotion else { return .identity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 8)),
            removal: .identity
        )
    }

    var body: some View {
        NavigationStack {
            Group {
                switch auth.authState {
                case .loading:
                    ProgressView("載入訊息…")
                case .signedOut:
                    signedOutView
                case .signedIn:
                    signedInView
                        .animation(nil, value: moderation.blockedUserIDs)
                        .appMotion(value: chat.conversationsAreLoading)
                        .appMotion(value: visibleConversations.isEmpty)
                        .transaction { transaction in
                            if !mayShowPrivateConversations {
                                transaction.animation = nil
                                transaction.disablesAnimations = true
                            }
                        }
                }
            }
            .navigationTitle("訊息")
            .background(AppTheme.screenBackground)
        }
        .fullScreenCover(isPresented: $showLogin) {
            LoginView(authViewModel: auth)
        }
        .onAppear {
            startIfSignedIn()
        }
        .onDisappear {
            chat.stopObservingConversations()
        }
        .onChange(of: auth.authState) { _, _ in
            startIfSignedIn()
        }
        .onChange(of: auth.user?.uid) { _, _ in
            startIfSignedIn()
        }
    }

    private var signedOutView: some View {
        ContentUnavailableView {
            Label("登入後使用聊天室", systemImage: "bubble.left.and.bubble.right.fill")
        } description: {
            Text("同社群評價作者私下交流；你可以隨時舉報訊息或封鎖對方。")
        } actions: {
            Button("登入 / 註冊") {
                showLogin = true
            }
            .buttonStyle(.borderedProminent)
            .tint(AppTheme.primary)
        }
    }

    @ViewBuilder
    private var signedInView: some View {
        if !mayShowPrivateConversations {
            ProgressView("載入對話…")
        } else if chat.conversationsAreLoading && chat.conversations.isEmpty {
            ProgressView("載入對話…")
                .appReveal()
        } else if let error = chat.conversationLoadError,
                  visibleConversations.isEmpty {
            ContentUnavailableView {
                Label("未能載入對話", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("重新載入") {
                    chat.observeConversations()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.primary)
            }
            .appReveal()
        } else if visibleConversations.isEmpty {
            ContentUnavailableView {
                Label("未有對話", systemImage: "bubble.left.and.bubble.right")
            } description: {
                Text("你可在診所評價的操作選單選擇「傳送訊息」開始對話。")
            }
            .appReveal()
        } else {
            List {
                if let error = chat.conversationLoadError {
                    Section {
                        Label(error, systemImage: "wifi.exclamationmark")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.warning)

                        Button("重新載入") {
                            chat.observeConversations()
                        }
                    }
                    .appReveal()
                }

                Section {
                    ForEach(visibleConversations) { conversation in
                        if let target = target(for: conversation) {
                            NavigationLink {
                                ChatThreadView(conversation: conversation, target: target)
                            } label: {
                                conversationRow(conversation, target: target)
                            }
                            .id("\(conversationOwnerUserID ?? "")-\(conversation.id)")
                            .transition(conversationRowTransition)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .transition(.identity)
            .animation(nil, value: moderation.blockedUserIDs)
            .appMotion(value: visibleConversations.map(\.id))
            .appMotion(value: chat.conversationLoadError)
            .refreshable {
                chat.observeConversations()
                await moderation.refreshPublicState()
            }
        }
    }

    private func conversationRow(_ conversation: ChatConversation, target: ChatTarget) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "person.crop.circle.fill")
                .font(.system(size: 38))
                .foregroundStyle(AppTheme.primary)

            VStack(alignment: .leading, spacing: 4) {
                Text(target.displayName)
                    .font(.headline)
                    .lineLimit(1)

                Text(conversation.lastMessage)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(conversation.lastMessageAt, style: .relative)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }

    private func target(for conversation: ChatConversation) -> ChatTarget? {
        guard mayShowPrivateConversations,
              let currentUserID,
              let otherID = conversation.otherUserID(for: currentUserID) else {
            return nil
        }
        return ChatTarget(
            userID: otherID,
            displayName: conversation.otherDisplayName(for: currentUserID)
        )
    }

    private func startIfSignedIn() {
        guard auth.authState == .signedIn, let currentUserID else {
            clearPrivateConversations()
            return
        }

        if conversationOwnerUserID != currentUserID {
            // Do not animate an old account's rows away. The owner guard above
            // hides them before a new observation is allowed to render.
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                conversationOwnerUserID = currentUserID
                chat.resetSession()
            }
        }
        chat.observeConversations()
        Task { await moderation.refreshPublicState() }
    }

    private func clearPrivateConversations() {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            conversationOwnerUserID = nil
            chat.resetSession()
        }
    }
}
