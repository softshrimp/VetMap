import Combine
import Foundation

#if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore

@MainActor
final class ChatStore: ObservableObject {
    static let shared = ChatStore()

    @Published private(set) var conversations: [ChatConversation] = []
    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var conversationsAreLoading = false
    @Published private(set) var messagesAreLoading = false
    @Published private(set) var isSending = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var conversationLoadError: String?
    @Published private(set) var messageLoadError: String?
    @Published private(set) var deviceStates: [String: ChatConversationDeviceState] = [:]
    @Published private(set) var deviceStateError: String?

    private let devicePreferences = ChatDevicePreferencesStore.shared

    private var conversationsListener: ListenerRegistration?
    private var messagesListener: ListenerRegistration?
    private var conversationsOwnerUserID: String?
    private var observedConversationsUserID: String?
    private var observedConversationID: String?
    private var observedMessagesUserID: String?
    private var conversationsObservationGeneration = 0
    private var messagesObservationGeneration = 0

    private var firestore: Firestore? {
        guard FirebaseApp.app() != nil else { return nil }
        return Firestore.firestore()
    }

    private var currentUser: User? {
        guard FirebaseApp.app() != nil else { return nil }
        return Auth.auth().currentUser
    }

    func observeConversations() {
        stopObservingConversations()
        guard let db = firestore, let uid = currentUser?.uid else {
            resetSession()
            return
        }

        if conversationsOwnerUserID != uid {
            conversations = []
            stopObservingMessages()
        }
        conversationsOwnerUserID = uid
        prepareDevicePreferences(userID: uid)
        observedConversationsUserID = uid
        conversationLoadError = nil
        conversationsAreLoading = true
        let observationGeneration = conversationsObservationGeneration
        conversationsListener = db.collection("conversations")
            .whereField("participantIds", arrayContains: uid)
            .order(by: "updatedAt", descending: true)
            .limit(to: 50)
            .addSnapshotListener { [weak self] snapshot, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    guard conversationsObservationGeneration == observationGeneration,
                          observedConversationsUserID == uid,
                          currentUser?.uid == uid else { return }
                    conversationsAreLoading = false
                    if let error {
                        conversationLoadError = "未能載入對話，請檢查網絡後重試。"
                        recordForDiagnostics(error, domain: "ChatStore.observeConversations")
                        return
                    }
                    do {
                        conversations = try snapshot?.documents.compactMap {
                            try $0.data(as: ChatConversation.self)
                        }.filter {
                            $0.otherUserID(for: uid) != nil
                        } ?? []
                        conversationLoadError = nil
                    } catch {
                        conversationLoadError = "部分對話資料未能讀取，請重新載入。"
                        recordForDiagnostics(error, domain: "ChatStore.decodeConversations")
                    }
                }
            }
    }

    func stopObservingConversations() {
        conversationsObservationGeneration &+= 1
        conversationsListener?.remove()
        conversationsListener = nil
        observedConversationsUserID = nil
        conversationsAreLoading = false
    }

    func observeMessages(conversationID: String, force: Bool = false) {
        guard force || observedConversationID != conversationID || messagesListener == nil else {
            return
        }
        stopObservingMessages()
        guard ChatConversationID.isSafeDocumentID(conversationID),
              let db = firestore,
              let uid = currentUser?.uid else {
            messageLoadError = "未能開啟此對話，請返回訊息列表再試。"
            return
        }

        observedConversationID = conversationID
        observedMessagesUserID = uid
        messageLoadError = nil
        messagesAreLoading = true
        let observationGeneration = messagesObservationGeneration
        messagesListener = db.collection("conversations")
            .document(conversationID)
            .collection("messages")
            .order(by: "sentAt", descending: ChatMessageWindow.fetchesNewestFirst)
            .limit(to: ChatMessageWindow.maximumCount)
            .addSnapshotListener { [weak self] snapshot, error in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    guard messagesObservationGeneration == observationGeneration,
                          observedConversationID == conversationID,
                          observedMessagesUserID == uid,
                          currentUser?.uid == uid else { return }
                    messagesAreLoading = false
                    if let error {
                        messageLoadError = "未能載入訊息，請檢查網絡後重試。"
                        recordForDiagnostics(error, domain: "ChatStore.observeMessages")
                        return
                    }
                    do {
                        let decoded = try snapshot?.documents.compactMap {
                            try $0.data(as: ChatMessage.self)
                        } ?? []
                        messages = ChatMessageWindow.chronological(decoded)
                        messageLoadError = nil
                    } catch {
                        messageLoadError = "部分訊息資料未能讀取，請重新載入。"
                        recordForDiagnostics(error, domain: "ChatStore.decodeMessages")
                    }
                }
            }
    }

    func stopObservingMessages() {
        messagesObservationGeneration &+= 1
        messagesListener?.remove()
        messagesListener = nil
        observedConversationID = nil
        observedMessagesUserID = nil
        messages = []
        messageLoadError = nil
        messagesAreLoading = false
    }

    func resetSession() {
        stopObservingConversations()
        stopObservingMessages()
        conversations = []
        messages = []
        conversationsOwnerUserID = nil
        conversationLoadError = nil
        messageLoadError = nil
        errorMessage = nil
        conversationsAreLoading = false
        messagesAreLoading = false
        isSending = false
        devicePreferences.clearSession()
        deviceStates = [:]
        deviceStateError = nil
    }

    func prepareDevicePreferences(userID: String) {
        guard currentUser?.uid == userID else { return }
        do {
            try devicePreferences.activate(userID: userID)
            deviceStates = devicePreferences.conversations
            deviceStateError = nil
        } catch {
            deviceStates = [:]
            deviceStateError = String(localized: "未能讀取本機對話設定；草稿暫時不會儲存。")
            recordForDiagnostics(error, domain: "ChatStore.loadDevicePreferences")
        }
    }

    func deviceState(for conversationID: String) -> ChatConversationDeviceState {
        guard currentUser?.uid == devicePreferences.ownerUserID else {
            return ChatConversationDeviceState()
        }
        return deviceStates[conversationID] ?? ChatConversationDeviceState()
    }

    func saveDraft(_ draft: String, retryBody: String?, conversationID: String, userID: String) {
        updateDeviceState(conversationID: conversationID, userID: userID) { state in
            state.draft = draft
            state.retryBody = retryBody
        }
    }

    func setMuted(_ muted: Bool, conversationID: String, userID: String) {
        updateDeviceState(conversationID: conversationID, userID: userID) { $0.isMuted = muted }
    }

    func isUnread(_ conversation: ChatConversation, userID: String) -> Bool {
        guard currentUser?.uid == userID,
              devicePreferences.ownerUserID == userID,
              conversation.lastSenderId != userID else { return false }
        let state = deviceState(for: conversation.id)
        return state.lastReadMessageID != conversation.lastMessageId
            && conversation.lastMessageAt >= (state.lastReadAt ?? .distantPast)
    }

    func markVisibleMessagesRead(conversationID: String, userID: String) {
        guard observedMessagesUserID == userID,
              observedConversationID == conversationID,
              let latestMessage = messages.last else { return }
        let previous = deviceState(for: conversationID)
        guard previous.lastReadMessageID != latestMessage.id,
              latestMessage.sentAt >= (previous.lastReadAt ?? .distantPast) else { return }
        updateDeviceState(conversationID: conversationID, userID: userID) { state in
            state.lastReadMessageID = latestMessage.id
            state.lastReadAt = latestMessage.sentAt
        }
    }

    private func updateDeviceState(
        conversationID: String,
        userID: String,
        update: (inout ChatConversationDeviceState) -> Void
    ) {
        guard currentUser?.uid == userID,
              devicePreferences.ownerUserID == userID,
              ChatConversationID.isSafeDocumentID(conversationID) else { return }
        var state = devicePreferences.state(for: conversationID)
        update(&state)
        guard state != devicePreferences.state(for: conversationID) else { return }
        do {
            try devicePreferences.update(state, conversationID: conversationID, userID: userID)
            deviceStates = devicePreferences.conversations
            deviceStateError = nil
        } catch {
            deviceStateError = String(localized: "未能儲存本機草稿或對話設定，請稍後再試。")
            recordForDiagnostics(error, domain: "ChatStore.saveDevicePreferences")
        }
    }

    func send(
        body originalBody: String,
        conversationID: String?,
        recipient: ChatTarget
    ) async throws -> String {
        guard let db = firestore, let user = currentUser else {
            throw FirebaseError.authenticationRequired
        }
        let body = originalBody.trimmingCharacters(in: .whitespacesAndNewlines)
        try ContentSafety.validate([body], maximumLength: 1_000)
        guard let canonicalID = ChatConversationID.make(user.uid, recipient.userID),
              conversationID == nil || conversationID == canonicalID else {
            throw ChatError.invalidRecipient
        }

        isSending = true
        defer {
            if currentUser?.uid == user.uid { isSending = false }
        }

        let now = Date()
        let messageID = db.collection("conversations")
            .document(canonicalID)
            .collection("messages")
            .document().documentID
        let message = ChatMessage(
            id: messageID,
            conversationId: canonicalID,
            senderId: user.uid,
            body: body,
            sentAt: now,
            isDeleted: false
        )
        let conversationReference = db.collection("conversations").document(canonicalID)
        let messageReference = conversationReference.collection("messages").document(messageID)
        let existingConversations = try await db.collection("conversations")
            .whereField("participantIds", arrayContains: user.uid)
            .getDocuments()
        guard currentUser?.uid == user.uid else { throw FirebaseError.authenticationRequired }
        let conversationExists = existingConversations.documents.contains {
            $0.documentID == canonicalID
        }
        let batch = db.batch()

        if conversationExists {
            batch.updateData([
                "lastMessageId": messageID,
                "lastMessage": body,
                "lastMessageAt": Timestamp(date: now),
                "lastSenderId": user.uid,
                "updatedAt": Timestamp(date: now)
            ], forDocument: conversationReference)
        } else {
            guard let sourceReviewID = recipient.sourceReviewID?
                .trimmingCharacters(in: .whitespacesAndNewlines),
                  ChatConversationID.isSafeDocumentID(sourceReviewID) else {
                throw ChatError.invalidSourceReview
            }
            let senderName = normalizedName(user.displayName)
            let recipientName = normalizedName(recipient.displayName)
            let participants = [user.uid, recipient.userID].sorted()
            let conversation = ChatConversation(
                id: canonicalID,
                participantIds: participants,
                participantNames: [
                    user.uid: senderName,
                    recipient.userID: recipientName
                ],
                sourceReviewId: sourceReviewID,
                lastMessageId: messageID,
                lastMessage: body,
                lastMessageAt: now,
                lastSenderId: user.uid,
                createdAt: now,
                updatedAt: now
            )
            batch.setData(try Firestore.Encoder().encode(conversation), forDocument: conversationReference)
        }
        batch.setData(try Firestore.Encoder().encode(message), forDocument: messageReference)

        do {
            try await batch.commit()
            guard currentUser?.uid == user.uid else { throw FirebaseError.authenticationRequired }
            errorMessage = nil
            return canonicalID
        } catch {
            if currentUser?.uid == user.uid { record(error, domain: "ChatStore.send") }
            throw error
        }
    }

    func deleteMessage(_ message: ChatMessage) async throws {
        guard let db = firestore, let uid = currentUser?.uid else {
            throw FirebaseError.authenticationRequired
        }
        guard message.senderId == uid, !message.isDeleted else {
            throw ChatError.cannotDeleteMessage
        }
        do {
            let conversationReference = db.collection("conversations")
                .document(message.conversationId)
            let messageReference = conversationReference.collection("messages")
                .document(message.id)
            let conversation = try await conversationReference.getDocument()
            let batch = db.batch()
            batch.updateData([
                    "body": "",
                    "isDeleted": true,
                    "deletedAt": FieldValue.serverTimestamp(),
                    "deletedBy": uid
                ], forDocument: messageReference)
            if conversation.data()?["lastMessageId"] as? String == message.id {
                batch.updateData(["lastMessage": "訊息已刪除"], forDocument: conversationReference)
            }
            try await batch.commit()
            errorMessage = nil
        } catch {
            record(error, domain: "ChatStore.deleteMessage")
            throw error
        }
    }

    func reportMessage(_ message: ChatMessage, reason: String) async throws {
        try await ModerationStore.shared.submitReport(
            targetType: .message,
            targetId: message.id,
            targetTitle: "聊天室訊息",
            clinicId: nil,
            conversationId: message.conversationId,
            reason: reason
        )
    }

    func block(_ userID: String) async throws {
        try await ModerationStore.shared.blockUser(userID)
        conversations.removeAll { $0.participantIds.contains(userID) }
    }

    private func normalizedName(_ value: String?) -> String {
        let name = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "VetMap 用戶" : String(name.prefix(80))
    }

    private func record(_ error: Error, domain: String) {
        errorMessage = error.localizedDescription
        CrashReporting.recordError(error, domain: domain)
    }

    private func recordForDiagnostics(_ error: Error, domain: String) {
        CrashReporting.recordError(error, domain: domain)
    }
}

#else
@MainActor
final class ChatStore: ObservableObject {
    static let shared = ChatStore()
    @Published private(set) var conversations: [ChatConversation] = []
    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var conversationsAreLoading = false
    @Published private(set) var messagesAreLoading = false
    @Published private(set) var isSending = false
    @Published private(set) var errorMessage: String?
    @Published private(set) var conversationLoadError: String?
    @Published private(set) var messageLoadError: String?
    @Published private(set) var deviceStates: [String: ChatConversationDeviceState] = [:]
    @Published private(set) var deviceStateError: String?

    func observeConversations() {}
    func stopObservingConversations() {}
    func observeMessages(conversationID: String, force: Bool = false) {}
    func stopObservingMessages() {}
    func resetSession() {
        conversations = []
        messages = []
        conversationLoadError = nil
        messageLoadError = nil
        errorMessage = nil
        conversationsAreLoading = false
        messagesAreLoading = false
    }
    func send(body: String, conversationID: String?, recipient: ChatTarget) async throws -> String {
        throw FirebaseError.notConfigured
    }
    func deleteMessage(_ message: ChatMessage) async throws { throw FirebaseError.notConfigured }
    func reportMessage(_ message: ChatMessage, reason: String) async throws { throw FirebaseError.notConfigured }
    func block(_ userID: String) async throws { throw FirebaseError.notConfigured }
    func prepareDevicePreferences(userID: String) {}
    func deviceState(for conversationID: String) -> ChatConversationDeviceState { ChatConversationDeviceState() }
    func saveDraft(_ draft: String, retryBody: String?, conversationID: String, userID: String) {}
    func setMuted(_ muted: Bool, conversationID: String, userID: String) {}
    func isUnread(_ conversation: ChatConversation, userID: String) -> Bool { false }
    func markVisibleMessagesRead(conversationID: String, userID: String) {}
}
#endif

enum ChatError: LocalizedError {
    case invalidRecipient
    case invalidSourceReview
    case cannotDeleteMessage

    var errorDescription: String? {
        switch self {
        case .invalidRecipient: "無法建立此對話。"
        case .invalidSourceReview: "請由已批准的社群評價重新開始對話。"
        case .cannotDeleteMessage: "只可刪除自己發出的訊息。"
        }
    }
}
