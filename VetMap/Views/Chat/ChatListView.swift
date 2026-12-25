import SwiftUI

struct ChatListView: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    @ObservedObject private var auth = AuthViewModel.shared
    @ObservedObject private var chat = ChatStore.shared
    @ObservedObject private var moderation = ModerationStore.shared
    @State private var showLogin = false
    @State private var unreadOnly = false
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
            guard !moderation.blockedUserIDs.contains(otherID) else { return false }
            return !unreadOnly || (
                chat.isUnread(conversation, userID: currentUserID)
                    && !chat.deviceState(for: conversation.id).isMuted
            )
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
            .organicBackground()
            .toolbar {
                if mayShowPrivateConversations {
                    ToolbarItem(placement: .topBarTrailing) {
                        Toggle(isOn: $unreadOnly) {
                            Label("只看未讀（不含靜音）", systemImage: unreadOnly ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                                .contentTransition(.symbolEffect(.replace))
                        }
                        .toggleStyle(.button)
                        .appSnappyMotion(value: unreadOnly)
                    }
                }
            }
        }
        .onChange(of: unreadOnly) { _, _ in
            Haptics.selection()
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
                Haptics.light()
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
        } else if unreadOnly, let error = chat.deviceStateError {
            ContentUnavailableView {
                Label("未讀標記暫時不可用", systemImage: "exclamationmark.bubble")
            } description: {
                Text(error)
            } actions: {
                Button("查看全部對話") {
                    Haptics.light()
                    unreadOnly = false
                }
            }
        } else if let error = chat.conversationLoadError,
                  visibleConversations.isEmpty {
            ContentUnavailableView {
                Label("未能載入對話", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("重新載入") {
                    Haptics.light()
                    chat.observeConversations()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.primary)
            }
            .appReveal()
        } else if visibleConversations.isEmpty {
            ContentUnavailableView {
                if unreadOnly {
                    Label("沒有未讀對話", systemImage: "checkmark.bubble")
                } else {
                    Label("未有對話", systemImage: "bubble.left.and.bubble.right")
                }
            } description: {
                if unreadOnly {
                    Text("靜音對話不會顯示在此篩選中。")
                } else {
                    Text("你可在診所評價的操作選單選擇「傳送訊息」開始對話。")
                }
            }
            .appReveal()
        } else {
            List {
                if let error = chat.deviceStateError {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(AppTheme.warning)
                }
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
                                ChatConversationRow(
                                    name: target.displayName,
                                    preview: conversation.lastMessage,
                                    date: conversation.lastMessageAt,
                                    isUnread: chat.isUnread(conversation, userID: currentUserID ?? ""),
                                    isMuted: chat.deviceState(for: conversation.id).isMuted,
                                    hasDraft: !chat.deviceState(for: conversation.id).draft.isEmpty
                                )
                            }
                            .id("\(conversationOwnerUserID ?? "")-\(conversation.id)")
                            .transition(conversationRowTransition)
                        }
                    }
                } footer: {
                    Text("未讀標記、草稿及靜音只適用於此裝置。靜音會隱藏未讀提示，並非推送通知設定。")
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .transition(.identity)
            .animation(nil, value: moderation.blockedUserIDs)
            .appMotion(value: visibleConversations.map(\.id))
            .appSnappyMotion(value: unreadOnly)
            .appMotion(value: chat.conversationLoadError)
            .refreshable {
                chat.observeConversations()
                await moderation.refreshPublicState()
            }
        }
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

private struct ChatConversationRow: View {
    let name: String
    let preview: String
    let date: Date
    let isUnread: Bool
    let isMuted: Bool
    let hasDraft: Bool

    var body: some View {
        HStack(spacing: 12) {
            ClinicAvatar(name: name, size: 46, font: .headline)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(name)
                        .font(isUnread && !isMuted ? .headline.weight(.bold) : .headline)
                        .lineLimit(1)

                    if isMuted {
                        Image(systemName: "bell.slash.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .contentTransition(.symbolEffect(.replace))
                            .accessibilityLabel("此裝置已靜音")
                    } else if isUnread {
                        Circle()
                            .fill(AppTheme.primary)
                            .frame(width: 8, height: 8)
                            .accessibilityLabel("未讀對話")
                    }
                }
                if hasDraft {
                    Label("有未傳送草稿", systemImage: "pencil")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(AppTheme.warning)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(AppTheme.warning.opacity(0.11), in: Capsule())
                        .appPop()
                }
                Text(preview)
                    .font(.subheadline)
                    .foregroundStyle(isUnread && !isMuted ? .primary : .secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 6)
            Text(date, style: .relative)
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.tertiary)
        }
        .appSnappyMotion(value: isUnread)
        .appSnappyMotion(value: isMuted)
        .appSnappyMotion(value: hasDraft)
        .padding(.vertical, 4)
    }
}
