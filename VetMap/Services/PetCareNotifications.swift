import Foundation
import UserNotifications

@MainActor
final class PetCareNotifications {
    static let shared = PetCareNotifications()
    private let center = UNUserNotificationCenter.current()
    private let prefix = "vetmap.petcare."
    private var retainedAccount: String?
    private var accountGeneration = 0
    private var petGenerations: [String: Int] = [:]
    private var requestGenerations: [String: Int] = [:]

    func requestPermission() async throws -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .denied: return false
        case .notDetermined: return try await center.requestAuthorization(options: [.alert, .sound])
        @unknown default: return false
        }
    }

    func isAuthorized() async -> Bool {
        let status = await center.notificationSettings().authorizationStatus
        return status == .authorized || status == .provisional || status == .ephemeral
    }

    func schedule(_ reminder: PetReminder, petID: String, userID: String) async throws {
        guard retainedAccount == userID, reminder.status == .active, reminder.dueAt > Date() else { return }
        let petKey = "\(prefix)\(userID).\(petID)."
        let requestKey = identifier(petID: petID, reminderID: reminder.id, userID: userID)
        requestGenerations[requestKey, default: 0] &+= 1
        let accountToken = accountGeneration
        let petToken = petGenerations[petKey, default: 0]
        let requestToken = requestGenerations[requestKey, default: 0]
        let identifier = "\(requestKey).\(UUID().uuidString)"
        let isCurrent = {
            self.retainedAccount == userID && self.accountGeneration == accountToken &&
            self.petGenerations[petKey, default: 0] == petToken &&
            self.requestGenerations[requestKey, default: 0] == requestToken
        }
        let authorized = await isAuthorized()
        guard isCurrent(), authorized else { return }
        let delay = reminder.dueAt.timeIntervalSinceNow
        guard delay > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = String(localized: "寵物照顧提醒")
        content.body = String(localized: "你有一項照顧安排到期，請開啟 VetMap 查看。")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        do {
            try await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        } catch {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            center.removeDeliveredNotifications(withIdentifiers: [identifier])
            if isCurrent() { throw error }
            return
        }
        guard isCurrent() else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            center.removeDeliveredNotifications(withIdentifiers: [identifier])
            return
        }
    }

    func remove(petID: String, userID: String) async {
        let petKey = "\(prefix)\(userID).\(petID)."
        invalidate(petID: petID, userID: userID)
        let token = petGenerations[petKey, default: 0]
        let accountToken = accountGeneration
        await remove(matching: petKey) {
            self.accountGeneration == accountToken && self.petGenerations[petKey, default: 0] == token
        }
    }

    func invalidate(petID: String, userID: String) {
        petGenerations["\(prefix)\(userID).\(petID).", default: 0] &+= 1
    }

    func removeAccount(_ userID: String) async {
        if retainedAccount == userID { accountGeneration &+= 1 }
        let token = accountGeneration
        await remove(matching: "\(prefix)\(userID).") { self.accountGeneration == token }
    }

    func retainAccount(_ userID: String?) {
        retainedAccount = userID
        accountGeneration &+= 1
        petGenerations = [:]
        requestGenerations = [:]
        let token = accountGeneration
        Task { await removeOtherAccounts(userID, token: token) }
    }

    private func removeOtherAccounts(_ userID: String?, token: Int) async {
        let allowedPrefix = userID.map { "\(prefix)\($0)." }
        let pending = await center.pendingNotificationRequests()
        guard retainedAccount == userID, accountGeneration == token else { return }
        let identifiers = pending.map(\.identifier).filter {
            let identifier = $0
            return identifier.hasPrefix(prefix) && !(allowedPrefix.map { identifier.hasPrefix($0) } ?? false)
        }
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        let delivered = await center.deliveredNotifications()
        guard retainedAccount == userID, accountGeneration == token else { return }
        let deliveredIDs = delivered.map(\.request.identifier).filter {
            let identifier = $0
            return identifier.hasPrefix(prefix) && !(allowedPrefix.map { identifier.hasPrefix($0) } ?? false)
        }
        center.removeDeliveredNotifications(withIdentifiers: deliveredIDs)
    }

    private func remove(matching value: String, isCurrent: () -> Bool) async {
        let pending = await center.pendingNotificationRequests()
        guard isCurrent() else { return }
        center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(value) })
        let delivered = await center.deliveredNotifications()
        guard isCurrent() else { return }
        center.removeDeliveredNotifications(withIdentifiers: delivered.map(\.request.identifier).filter { $0.hasPrefix(value) })
    }

    private func identifier(petID: String, reminderID: String, userID: String) -> String {
        "\(prefix)\(userID).\(petID).\(reminderID)"
    }
}
