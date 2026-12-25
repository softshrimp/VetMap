import Foundation
import Observation

#if canImport(FirebaseFunctions)
import FirebaseFunctions
#endif

extension Notification.Name {
    static let petCareSharingDidChange = Notification.Name("petCareSharingDidChange")
}

struct PetSharingInvitation: Equatable {
    let code: String
    let role: String
    let expiresAt: Date
}

struct PetSharingPreview: Equatable {
    let petID: String
    let name: String
    let role: String
    let expiresAt: Date
}

@MainActor @Observable
final class PetSharingStore {
    private(set) var isBusy = false
    private(set) var errorMessage: String?
    private(set) var invitation: PetSharingInvitation?
    private(set) var preview: PetSharingPreview?
    private(set) var joinedPetID: String?
    private var generation = 0
    private var previewGeneration = 0
    private var inspectedCode: String?

    private struct Response {
        let data: [String: Any]
        let userID: String
        let generation: Int
    }

    func reset() {
        generation &+= 1
        isBusy = false
        errorMessage = nil
        invitation = nil
        clearPreview()
        joinedPetID = nil
    }

    func clearPreview() {
        previewGeneration &+= 1
        preview = nil
        inspectedCode = nil
    }

    func create(petID: String, role: String) async {
        guard !isBusy else { return }
        invitation = nil
        guard let response = await perform("createPetInvite", data: ["petID": petID, "role": role]),
              isCurrent(response) else { return }
        let data = response.data
        guard let code = data["code"] as? String, !code.isEmpty,
              let returnedRole = data["role"] as? String,
              returnedRole == role, ["viewer", "editor"].contains(returnedRole),
              let expiresAt = expiration(from: data) else {
            showUnconfirmedResult()
            return
        }
        invitation = PetSharingInvitation(code: code, role: returnedRole, expiresAt: expiresAt)
    }

    func inspect(code: String) async {
        guard !isBusy else { return }
        clearPreview()
        let requestPreviewGeneration = previewGeneration
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let response = await perform("inspectPetInvite", data: ["code": normalizedCode]),
              isCurrent(response), previewGeneration == requestPreviewGeneration else { return }
        let data = response.data
        guard let petID = data["petID"] as? String, !petID.isEmpty,
              let name = data["name"] as? String, !name.isEmpty,
              let role = data["role"] as? String, ["viewer", "editor"].contains(role),
              let expiresAt = expiration(from: data) else {
            showUnconfirmedResult()
            return
        }
        preview = PetSharingPreview(petID: petID, name: name, role: role, expiresAt: expiresAt)
        inspectedCode = normalizedCode
    }

    func accept(code: String) async {
        let normalizedCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let preview, inspectedCode == normalizedCode else {
            errorMessage = String(localized: "邀請碼已更改，請重新查看邀請後再接納。")
            return
        }
        guard let response = await perform("acceptPetInvite", data: ["code": normalizedCode]),
              isCurrent(response) else { return }
        guard response.data["joined"] as? Bool == true,
              let petID = response.data["petID"] as? String,
              petID == preview.petID else {
            showUnconfirmedResult()
            return
        }
        joinedPetID = petID
        clearPreview()
        NotificationCenter.default.post(name: .petCareSharingDidChange, object: nil)
    }

    func revokeInvitation(petID: String) async {
        guard let response = await perform("revokePetInvite", data: ["petID": petID]),
              isCurrent(response) else { return }
        guard response.data["revoked"] as? Bool == true else {
            showUnconfirmedResult()
            return
        }
        invitation = nil
    }

    func changeMember(petID: String, memberID: String, role: String) async -> Bool {
        guard let response = await perform("changePetMember", data: [
            "petID": petID, "memberID": memberID, "role": role,
        ]), isCurrent(response) else { return false }
        guard response.data["updated"] as? Bool == true else {
            showUnconfirmedResult()
            return false
        }
        NotificationCenter.default.post(name: .petCareSharingDidChange, object: nil)
        return true
    }

    private func perform(_ name: String, data: [String: String]) async -> Response? {
        guard !isBusy, AuthViewModel.shared.authState == .signedIn,
              let uid = AuthViewModel.shared.user?.uid else { return nil }
        let requestGeneration = generation
        isBusy = true
        errorMessage = nil
        defer { if generation == requestGeneration { isBusy = false } }
        #if canImport(FirebaseFunctions)
        do {
            let result = try await Functions.functions(region: "asia-east1")
                .httpsCallable(name).call(data)
            guard generation == requestGeneration,
                  AuthViewModel.shared.authState == .signedIn,
                  AuthViewModel.shared.user?.uid == uid else { return nil }
            guard let value = result.data as? [String: Any] else {
                showUnconfirmedResult()
                return nil
            }
            return Response(data: value, userID: uid, generation: requestGeneration)
        } catch {
            guard generation == requestGeneration,
                  AuthViewModel.shared.authState == .signedIn,
                  AuthViewModel.shared.user?.uid == uid else { return nil }
            errorMessage = String(localized: "家庭共享未能完成。請確認已登入、邀請碼仍然有效，或稍後再試。")
            CrashReporting.recordError(error, domain: "PetSharingStore.\(name)")
            return nil
        }
        #else
        errorMessage = String(localized: "此版本未能連接家庭共享服務。")
        return nil
        #endif
    }

    private func isCurrent(_ response: Response) -> Bool {
        response.generation == generation
            && AuthViewModel.shared.authState == .signedIn
            && AuthViewModel.shared.user?.uid == response.userID
    }

    private func expiration(from data: [String: Any]) -> Date? {
        guard let milliseconds = data["expiresAt"] as? NSNumber,
              milliseconds.doubleValue.isFinite,
              milliseconds.doubleValue > 0 else { return nil }
        return Date(timeIntervalSince1970: milliseconds.doubleValue / 1_000)
    }

    private func showUnconfirmedResult() {
        errorMessage = String(localized: "未能確認家庭共享結果，請重新整理後再試。")
    }
}
