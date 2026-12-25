import SwiftUI

struct ChatThreadView: View {
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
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
    @State private var showClinicPicker = false
    @State private var threadIsVisible = false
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
                    if let deviceConversationID, let userID = messagesOwnerUserID {
                        Button {
                            Haptics.selection()
                            let muted = chat.deviceState(for: deviceConversationID).isMuted
                            chat.setMuted(!muted, conversationID: deviceConversationID, userID: userID)
                        } label: {
                            if chat.deviceState(for: deviceConversationID).isMuted {
                                Label("取消本機靜音", systemImage: "bell")
                            } else {
                                Label("在此裝置靜音", systemImage: "bell.slash")
                            }
                        }
                    }
                    Button {
                        Haptics.light()
                        showClinicPicker = true
                    } label: {
                        Label("加入診所名片", systemImage: "cross.case")
                    }
                    .disabled(!mayShowPrivateMessages)
                    Button(role: .destructive) {
                        Haptics.warning()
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
            threadIsVisible = true
            startMessagesForCurrentUser()
        }
        .onDisappear {
            persistDraft()
            threadIsVisible = false
            chat.stopObservingMessages()
        }
        .sheet(isPresented: $showClinicPicker) {
            ChatClinicPicker { clinic in
                let card = ChatClinicCard.body(for: clinic)
                let combined = draft.isEmpty ? card : draft + "\n\n" + card
                guard combined.count <= 1_000 else {
                    notice = String(localized: "加入名片後超過 1,000 字，請先縮短草稿。")
                    return
                }
                draft = combined
                persistDraft()
            }
        }
        .task(id: draft) {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            persistDraft()
        }
        .onChange(of: failedMessageBody) { _, _ in persistDraft() }
        .onChange(of: showClinicPicker) { _, isPresented in
            if !isPresented { markRead() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { markRead() }
            else { persistDraft() }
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
            markRead()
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
                Button(reason) {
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

    @ViewBuilder
    private var messagesView: some View {
        if !mayShowPrivateMessages {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if conversationID == nil {
            ContentUnavailableView {
                Label("開始對話", systemImage: "bubble.left")
            } description: {
                Text("向 \(target.displayName) 傳送第一則訊息。")
            }
            .frame(maxHeight: .infinity)
        } else if chat.messagesAreLoading && chat.messages.isEmpty {
            ProgressView("載入訊息…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let error = chat.messageLoadError,
                  chat.messages.isEmpty {
            ContentUnavailableView {
                Label("未能載入訊息", systemImage: "wifi.exclamationmark")
            } description: {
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
                            .foregroundStyle(AppTheme.warning)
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
                                    .transition(messageRowTransition)
                            }
                        }
                        .padding(14)
                        .animation(
                            allowsMessageEntryAnimation
                                ? AppMotion.animation(reduceMotion: reduceMotion)
                                : nil,
                            value: chat.messages.map(\.id)
                        )
                    }
                    .organicBackground()
                    .scrollDismissesKeyboard(.interactively)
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
    private var messageRowTransition: AnyTransition {
        guard allowsMessageEntryAnimation else { return .identity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 8)),
            removal: .identity
        )
    }

    private func messageRow(_ message: ChatMessage) -> some View {
        let isMine = message.senderId == auth.user?.uid
        let bubbleShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return HStack(alignment: .bottom, spacing: 8) {
            if isMine { Spacer(minLength: 48) }

            if !isMine {
                ClinicAvatar(name: target.displayName, size: 28, font: .caption2)
                    .padding(.bottom, 18)
                    .accessibilityHidden(true)
            }

            VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
                Text(message.isDeleted ? "訊息已刪除" : message.body)
                    .font(.body)
                    .foregroundStyle(
                        message.isDeleted
                            ? Color.secondary
                            : (isMine ? Color.white : Color.primary)
                    )
                    .padding(.horizontal, 13)
                    .padding(.vertical, 9)
                    .background {
                        if message.isDeleted {
                            bubbleShape.fill(Color(.tertiarySystemFill))
                        } else if isMine {
                            bubbleShape
                                .fill(
                                    LinearGradient(
                                        colors: [AppTheme.primary, AppTheme.primary.opacity(0.88)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .shadow(color: AppTheme.primary.opacity(0.16), radius: 5, y: 2)
                        } else {
                            bubbleShape
                                .fill(Color(.secondarySystemGroupedBackground))
                                .overlay(bubbleShape.stroke(AppTheme.hairline, lineWidth: 1))
                                .shadow(color: .black.opacity(0.03), radius: 4, y: 1)
                        }
                    }

                Text(message.sentAt, style: .time)
                    .font(.caption2)
                    .monospacedDigit()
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

            if !isMine { Spacer(minLength: 48) }
        }
    }

    private var composer: some View {
        VStack(spacing: 0) {
            if let error = chat.deviceStateError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(AppTheme.warning)
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
            }
            if failedMessageBody != nil {
                failedMessageBanner
                    .appBanner()
            }

            if draft.count >= 850 {
                HStack {
                    Spacer()
                    Text("\(draft.count) / 1000")
                        .font(.caption2.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(draft.count > 1_000 ? .red : AppTheme.warning)
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .appPop()
            }

            HStack(alignment: .bottom, spacing: 8) {
                Button {
                    Haptics.light()
                    showClinicPicker = true
                } label: {
                    Image(systemName: "cross.case.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                        .frame(width: 44, height: 44)
                        .background(AppTheme.primary.opacity(colorScheme == .dark ? 0.24 : 0.11), in: Circle())
                }
                .buttonStyle(.appCard)
                .disabled(!mayShowPrivateMessages || chat.isSending)
                .accessibilityLabel("加入診所名片")

                TextField("輸入訊息", text: $draft, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        AppTheme.cardFill(for: colorScheme),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(AppTheme.hairline, lineWidth: 1)
                    )

                let canSend = !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    && draft.count <= 1_000
                    && !chat.isSending
                    && failedMessageBody == nil

                Button {
                    send()
                } label: {
                    Group {
                        if chat.isSending {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.title2)
                                .foregroundStyle(canSend ? AppTheme.primary : Color.secondary.opacity(0.45))
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .disabled(
                    draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || draft.count > 1_000
                        || chat.isSending
                        || failedMessageBody != nil
                )
                .appSnappyMotion(value: canSend)
                .appSnappyMotion(value: chat.isSending)
                .accessibilityLabel("傳送訊息")
            }
            .padding(12)
        }
        .background(.bar)
        .appMotion(value: failedMessageBody != nil)
        .appSnappyMotion(value: draft.count >= 850)
    }

    private var failedMessageBanner: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "exclamationmark.arrow.triangle.2.circlepath")
                .foregroundStyle(AppTheme.warning)
                .accessibilityHidden(true)

            Text("上一則訊息未能送出")
                .font(.footnote.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)

            Button("放棄") {
                Haptics.light()
                failedMessageBody = nil
            }
            .font(.footnote.weight(.semibold))
            .disabled(chat.isSending)
            .accessibilityLabel("放棄上一則訊息")

            Button("重試") {
                Haptics.light()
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
                persistDraft()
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
                Haptics.warning()
                notice = error.localizedDescription
                persistDraft()
            }
        }
    }

    private func deleteMessage(_ message: ChatMessage) {
        guard let actionUserID = auth.user?.uid, mayShowPrivateMessages else { return }
        Task {
            do {
                try await chat.deleteMessage(message)
                Haptics.medium()
            } catch {
                guard mayHandlePrivateResult(for: actionUserID) else { return }
                Haptics.warning()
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
                notice = "舉報已送出，管理員會盡快審核。"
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
                notice = "已封鎖 \(target.displayName)。"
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
        chat.prepareDevicePreferences(userID: currentUserID)
        if let deviceConversationID {
            let saved = chat.deviceState(for: deviceConversationID)
            draft = saved.draft
            failedMessageBody = saved.retryBody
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
            showClinicPicker = false
            chat.resetSession()
        }
    }

    private func mayHandlePrivateResult(for userID: String) -> Bool {
        mayShowPrivateMessages && auth.user?.uid == userID && messagesOwnerUserID == userID
    }

    private var deviceConversationID: String? {
        guard let messagesOwnerUserID else { return nil }
        return conversationID ?? ChatConversationID.make(messagesOwnerUserID, target.userID)
    }

    private func persistDraft() {
        guard mayShowPrivateMessages,
              let userID = messagesOwnerUserID,
              let deviceConversationID else { return }
        chat.saveDraft(draft, retryBody: failedMessageBody, conversationID: deviceConversationID, userID: userID)
    }

    private func markRead() {
        guard scenePhase == .active,
              threadIsVisible,
              !showClinicPicker,
              mayShowPrivateMessages,
              let userID = messagesOwnerUserID,
              let conversationID else { return }
        chat.markVisibleMessagesRead(conversationID: conversationID, userID: userID)
    }
}
