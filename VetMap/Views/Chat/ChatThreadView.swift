import SwiftUI

struct ChatThreadView: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    @ObservedObject private var auth = AuthViewModel.shared
    @ObservedObject private var chat = ChatStore.shared

    let target: ChatTarget
    @State private var conversationID: String?
    @State private var draft = ""
    @State private var failedMessageBody: String?
    @State private var selectedReportMessage: ChatMessage?
    @State private var showReportReasons = false
    @State private var showBlockConfirmation = false
    @State private var didBlock = false
    @State private var notice: String?
    /// `ChatStore` is shared. Scope its rendered snapshot to the user that
    /// started this thread so old-account messages cannot cross a session edge.
    @State private var messagesOwnerUserID: String?
    @State private var privateContentIsCleared = false
    @State private var finishedInitialMessageLoad = false
    @Environment(\.dismiss) private var dismiss

    init(conversation: ChatConversation? = nil, target: ChatTarget) {
        self.target = target
        _conversationID = State(initialValue: conversation?.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            safetyBanner
            messagesView
            composer
        }
        .transaction { transaction in
            if !mayShowPrivateMessages {
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
        }
        .navigationTitle(target.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button(role: .destructive) {
                        showBlockConfirmation = true
                    } label: {
                        Label("封鎖用戶", systemImage: "person.crop.circle.badge.xmark")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("對話操作")
            }
        }
        .onAppear {
            startMessagesForCurrentUser()
        }
        .onDisappear {
            chat.stopObservingMessages()
        }
        .onChange(of: auth.authState) { _, state in
            guard state != .signedIn else { return }
            clearPrivateContentAndDismiss()
        }
        .onChange(of: auth.user?.uid) { oldUserID, newUserID in
            guard oldUserID != nil, oldUserID != newUserID else { return }
            clearPrivateContentAndDismiss()
        }
        .onChange(of: chat.messages.map(\.id)) { _, _ in
            // Keep the initial Firestore snapshot static; only later arrivals
            // receive the entry transition.
            guard !finishedInitialMessageLoad, mayShowPrivateMessages else { return }
            withTransaction(Transaction(animation: nil)) {
                finishedInitialMessageLoad = true
            }
        }
        .confirmationDialog(
            "舉報此訊息",
            isPresented: $showReportReasons,
            titleVisibility: .visible
        ) {
            ForEach(["騷擾或冒犯", "仇恨或危險內容", "廣告或詐騙", "不實內容", "其他"], id: \.self) { reason in
                Button(LocalizedStringKey(reason)) {
                    submitReport(reason: reason)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("舉報會交由 VetMap 管理員審核。")
        }
        .alert("封鎖 \(target.displayName)？", isPresented: $showBlockConfirmation) {
            Button("取消", role: .cancel) {}
            Button("封鎖", role: .destructive) {
                blockUser()
            }
        } message: {
            Text("封鎖後，雙方不能再互傳新訊息；此對話亦會從你的訊息列表隱藏。")
        }
        .alert("聊天室", isPresented: Binding(
            get: { notice != nil },
            set: { if !$0 { notice = nil } }
        )) {
            Button("好", role: .cancel) {
                if didBlock { dismiss() }
            }
        } message: {
            Text(notice ?? "")
        }
    }

    private var safetyBanner: some View {
        Label("請勿分享密碼、信用卡或醫療緊急資料；緊急情況請直接聯絡診所。", systemImage: "shield.checkered")
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(AppTheme.warning.opacity(0.10))
    }

    @ViewBuilder
    private var messagesView: some View {
        if !mayShowPrivateMessages {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if conversationID == nil {
            PetStateView(.sleeping, "開始對話") {
                Text("向 \(target.displayName) 傳送第一則訊息。")
            }
            .frame(maxHeight: .infinity)
        } else if chat.messagesAreLoading && chat.messages.isEmpty {
            PawTrailLoader("載入訊息…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = chat.messageLoadError,
                  chat.messages.isEmpty {
            PetStateView(.alert, "未能載入訊息") {
                Text(error)
            } actions: {
                Button("重新載入") {
                    retryMessages()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.primary)
            }
            .frame(maxHeight: .infinity)
        } else {
            VStack(spacing: 0) {
                if let error = chat.messageLoadError {
                    HStack(spacing: 10) {
                        Label(error, systemImage: "wifi.exclamationmark")
                            .font(.footnote)
                            .foregroundStyle(AppTheme.warningInk)
                        Spacer(minLength: 8)
                        Button("重試") { retryMessages() }
                            .font(.footnote.weight(.semibold))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(AppTheme.warning.opacity(0.10))
                    .appReveal()
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(chat.messages) { message in
                                messageRow(message)
                                    .id(message.id)
                                    .transition(
                                        messageRowTransition(
                                            isMine: message.senderId == auth.user?.uid
                                        )
                                    )
                            }
                        }
                        .padding(14)
                        .animation(
                            allowsMessageEntryAnimation
                                ? AppMotion.animation(.arrive, reduceMotion: reduceMotion)
                                : nil,
                            value: chat.messages.map(\.id)
                        )
                    }
                    .background(AppTheme.screenBackground)
                    .onAppear {
                        if let lastID = chat.messages.last?.id {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                    .onChange(of: chat.messages.last?.id) { _, lastID in
                        if let lastID {
                            withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
                                proxy.scrollTo(lastID, anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .appMotion(value: chat.messageLoadError)
        }
    }

    private var mayShowPrivateMessages: Bool {
        auth.authState == .signedIn
            && auth.user?.uid != nil
            && auth.user?.uid == messagesOwnerUserID
            && !privateContentIsCleared
    }

    private var allowsMessageEntryAnimation: Bool {
        mayShowPrivateMessages && finishedInitialMessageLoad && !reduceMotion
    }

    /// New messages get a short entrance. Deletions, account changes, and blocks
    /// use identity removal so text is not retained for a visual exit effect.
    private func messageRowTransition(isMine: Bool) -> AnyTransition {
        guard allowsMessageEntryAnimation else { return .identity }
        return .asymmetric(
            insertion: .opacity.combined(
                with: .scale(scale: 0.72, anchor: isMine ? .bottomTrailing : .bottomLeading)
            ),
            removal: .identity
        )
    }

    private func messageRow(_ message: ChatMessage) -> some View {
        let isMine = message.senderId == auth.user?.uid
        return HStack {
            if isMine { Spacer(minLength: 54) }

            VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                Text(message.isDeleted ? String(localized: "訊息已刪除") : message.body)
                    .font(.body)
                    .foregroundStyle(
                        message.isDeleted
                            ? Color.secondary
                            : (isMine ? Color.white : Color.primary)
                    )
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        message.isDeleted
                            ? Color(.tertiarySystemFill)
                            : (isMine ? AppTheme.primary : AppTheme.card),
                        in: ChatBubbleShape(isMine: isMine)
                    )

                Text(message.sentAt, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .contextMenu {
                if !message.isDeleted {
                    if isMine {
                        Button(role: .destructive) {
                            deleteMessage(message)
                        } label: {
                            Label("刪除訊息", systemImage: "trash")
                        }
                    } else {
                        Button(role: .destructive) {
                            selectedReportMessage = message
                            showReportReasons = true
                        } label: {
                            Label("舉報訊息", systemImage: "flag")
                        }
                    }
                }
            }

            if !isMine { Spacer(minLength: 54) }
        }
    }

    private var composer: some View {
        VStack(spacing: 0) {
            if failedMessageBody != nil {
                failedMessageBanner
                    .appReveal()
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField("輸入訊息", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 11)
                    .background(
                        AppTheme.surface,
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                    )

                Button {
                    send()
                } label: {
                    // 有字先亮起；送出中向上流動，唔使另一個轉圈。
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.title)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(AppTheme.primaryInk)
                        .symbolEffect(.pulse, isActive: chat.isSending && !reduceMotion)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .disabled(
                    draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || draft.count > 1_000
                        || chat.isSending
                        || failedMessageBody != nil
                )
                .accessibilityLabel("傳送訊息")
            }
            .padding(12)
        }
        .background(.bar)
        .appMotion(value: failedMessageBody != nil)
    }

    private var failedMessageBanner: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "exclamationmark.arrow.triangle.2.circlepath")
                .foregroundStyle(AppTheme.warningInk)
                .accessibilityHidden(true)

            Text("上一則訊息未能送出")
                .font(.footnote.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            Button("放棄") {
                failedMessageBody = nil
            }
            .font(.footnote.weight(.semibold))
            .disabled(chat.isSending)
            .accessibilityLabel("放棄上一則訊息")

            Button("重試") {
                retryFailedMessage()
            }
            .font(.footnote.weight(.semibold))
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: AppTheme.compactRadius))
            .tint(AppTheme.primary)
            .disabled(chat.isSending)
            .accessibilityLabel("重試上一則訊息")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(AppTheme.warning.opacity(0.10))
        .accessibilityElement(children: .contain)
    }

    private func retryMessages() {
        guard mayShowPrivateMessages, let conversationID else { return }
        chat.observeMessages(conversationID: conversationID, force: true)
    }

    private func send() {
        guard failedMessageBody == nil else { return }
        let body = draft
        draft = ""
        send(body: body, recoverIntoComposerOnFailure: true)
    }

    private func retryFailedMessage() {
        guard let failedMessageBody else { return }
        send(body: failedMessageBody, recoverIntoComposerOnFailure: false)
    }

    private func send(
        body: String,
        recoverIntoComposerOnFailure: Bool
    ) {
        guard let sendingUserID = auth.user?.uid,
              mayShowPrivateMessages else { return }
        Task {
            do {
                let id = try await chat.send(
                    body: body,
                    conversationID: conversationID,
                    recipient: target
                )
                guard mayHandlePrivateResult(for: sendingUserID) else { return }
                if conversationID == nil {
                    conversationID = id
                    chat.observeMessages(conversationID: id)
                }
                if failedMessageBody == body {
                    failedMessageBody = nil
                }
                Haptics.success()
            } catch {
                guard mayHandlePrivateResult(for: sendingUserID) else { return }
                if recoverIntoComposerOnFailure {
                    let recovery = ChatDraftFailureRecovery.recover(
                        failedBody: body,
                        currentDraft: draft
                    )
                    draft = recovery.composerDraft
                    failedMessageBody = recovery.retryBody
                } else {
                    failedMessageBody = body
                }
                notice = error.localizedDescription
            }
        }
    }

    private func deleteMessage(_ message: ChatMessage) {
        guard let actionUserID = auth.user?.uid, mayShowPrivateMessages else { return }
        Task {
            do {
                try await chat.deleteMessage(message)
            } catch {
                guard mayHandlePrivateResult(for: actionUserID) else { return }
                notice = error.localizedDescription
            }
        }
    }

    private func submitReport(reason: String) {
        guard let message = selectedReportMessage,
              let actionUserID = auth.user?.uid,
              mayShowPrivateMessages else { return }
        selectedReportMessage = nil
        Task {
            do {
                try await chat.reportMessage(message, reason: reason)
                guard mayHandlePrivateResult(for: actionUserID) else { return }
                notice = String(localized: "舉報已送出，管理員會盡快審核。")
            } catch {
                guard mayHandlePrivateResult(for: actionUserID) else { return }
                notice = error.localizedDescription
            }
        }
    }

    private func blockUser() {
        guard let actionUserID = auth.user?.uid, mayShowPrivateMessages else { return }
        Task {
            do {
                try await chat.block(target.userID)
                guard mayHandlePrivateResult(for: actionUserID) else { return }
                clearPrivateContentWithoutAnimation()
                didBlock = true
                notice = String(localized: "已封鎖 \(target.displayName)。")
            } catch {
                guard mayHandlePrivateResult(for: actionUserID) else { return }
                notice = error.localizedDescription
            }
        }
    }

    private func startMessagesForCurrentUser() {
        guard auth.authState == .signedIn, let currentUserID = auth.user?.uid else {
            clearPrivateContentWithoutAnimation()
            return
        }

        // A freshly presented thread must never reuse a prior thread's shared
        // snapshot, even if it belongs to the same account.
        withTransaction(Transaction(animation: nil)) {
            messagesOwnerUserID = currentUserID
            privateContentIsCleared = false
            finishedInitialMessageLoad = false
            chat.stopObservingMessages()
        }
        if let conversationID {
            chat.observeMessages(conversationID: conversationID)
        }
    }

    private func clearPrivateContentAndDismiss() {
        clearPrivateContentWithoutAnimation()
        dismiss()
    }

    private func clearPrivateContentWithoutAnimation() {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            privateContentIsCleared = true
            messagesOwnerUserID = nil
            finishedInitialMessageLoad = false
            draft = ""
            failedMessageBody = nil
            selectedReportMessage = nil
            chat.resetSession()
        }
    }

    private func mayHandlePrivateResult(for userID: String) -> Bool {
        mayShowPrivateMessages && auth.user?.uid == userID && messagesOwnerUserID == userID
    }
}
