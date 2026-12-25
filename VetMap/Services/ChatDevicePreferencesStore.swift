import Foundation

@MainActor
final class ChatDevicePreferencesStore {
    static let shared = ChatDevicePreferencesStore()

    private(set) var ownerUserID: String?
    private(set) var conversations: [String: ChatConversationDeviceState] = [:]

    func activate(userID: String) throws {
        guard ownerUserID != userID else { return }
        clearSession()
        let url = try fileURL(for: userID)
        if FileManager.default.fileExists(atPath: url.path) {
            let data = try Data(contentsOf: url)
            conversations = try JSONDecoder().decode(
                [String: ChatConversationDeviceState].self, from: data
            )
        }
        ownerUserID = userID
    }

    func state(for conversationID: String) -> ChatConversationDeviceState {
        conversations[conversationID] ?? ChatConversationDeviceState()
    }

    func update(_ state: ChatConversationDeviceState, conversationID: String, userID: String) throws {
        guard ownerUserID == userID else { return }
        var updated = conversations
        updated[conversationID] = state
        let data = try JSONEncoder().encode(updated)
        var url = try fileURL(for: userID)
        var options: Data.WritingOptions = .atomic
        #if os(iOS)
        options.insert(.completeFileProtection)
        #endif
        try data.write(to: url, options: options)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
        conversations = updated
    }

    func clearSession() {
        ownerUserID = nil
        conversations = [:]
    }

    func removeAccount(userID: String) throws {
        if ownerUserID == userID { clearSession() }
        let url = try fileURL(for: userID)
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    private func fileURL(for userID: String) throws -> URL {
        var directory = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        ).appendingPathComponent("VetMap/ChatPreferences", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        let filename = Data(userID.utf8).base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "=", with: "")
        return directory.appendingPathComponent(filename).appendingPathExtension("json")
    }
}
