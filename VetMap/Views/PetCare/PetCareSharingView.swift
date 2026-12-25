import SwiftUI
import UIKit

struct PetCareSharingView: View {
    let petID: String
    let ownerID: String
    let memberIDs: [String]
    let editorIDs: [String]
    @ObservedObject private var auth = AuthViewModel.shared
    @State private var store = PetSharingStore()
    @State private var selectedRole = "viewer"
    @State private var removedMembers = Set<String>()
    @State private var changedRoles: [String: String] = [:]
    @State private var pendingRemoval: String?
    @State private var showsRevokeConfirmation = false
    @State private var sessionUserID: String?
    @Environment(\.dismiss) private var dismiss

    private var mayShowSharing: Bool {
        auth.authState == .signedIn
            && sessionUserID != nil
            && auth.user?.uid == sessionUserID
            && (sessionUserID == ownerID || memberIDs.contains(sessionUserID ?? ""))
    }

    private var visibleMembers: [PetSharingMember] {
        memberIDs.compactMap { memberID in
            guard memberID != ownerID, !removedMembers.contains(memberID) else { return nil }
            return PetSharingMember(
                id: memberID,
                canEdit: changedRoles[memberID].map { $0 == "editor" } ?? editorIDs.contains(memberID)
            )
        }
    }

    private var removalTitle: LocalizedStringKey {
        pendingRemoval == sessionUserID ? "退出家庭共享？" : "移除這位成員的權限？"
    }

    var body: some View {
        List {
            if mayShowSharing {
                PetSharingScopeSection()
                if let error = store.errorMessage {
                    PetSharingErrorSection(message: error)
                        .appBanner()
                }
                if sessionUserID == ownerID {
                    PetSharingInvitationSection(
                        role: $selectedRole,
                        invitation: store.invitation,
                        onCreate: createInvitation,
                        onRevoke: {
                            Haptics.warning()
                            showsRevokeConfirmation = true
                        }
                    )
                    PetSharingMembersSection(
                        members: visibleMembers,
                        onChangeRole: changeRole,
                        onRemove: {
                            Haptics.warning()
                            pendingRemoval = $0
                        }
                    )
                } else {
                    PetSharingMemberAccessSection(
                        canEdit: editorIDs.contains(sessionUserID ?? ""),
                        onLeave: {
                            Haptics.warning()
                            pendingRemoval = sessionUserID
                        }
                    )
                }
                if store.isBusy { ProgressView("更新家庭共享…") }
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appMotion(value: store.invitation?.code)
        .appMotion(value: visibleMembers.map(\.id))
        .appMotion(value: store.errorMessage)
        .navigationTitle("家庭共享")
        .disabled(store.isBusy || !mayShowSharing)
        .onAppear { sessionUserID = auth.user?.uid }
        .onChange(of: auth.user?.uid) { _, _ in clearSessionAndDismiss() }
        .onChange(of: auth.authState) { _, state in
            if state != .signedIn { clearSessionAndDismiss() }
        }
        .onChange(of: memberIDs) { _, members in
            removedMembers.formIntersection(members)
            if let sessionUserID, sessionUserID != ownerID, !members.contains(sessionUserID) {
                clearSessionAndDismiss()
            }
        }
        .onChange(of: editorIDs) { _, editors in
            changedRoles = changedRoles.filter { member, role in
                (role == "editor") != editors.contains(member)
            }
        }
        .confirmationDialog("撤銷尚未使用的邀請碼？", isPresented: $showsRevokeConfirmation, titleVisibility: .visible) {
            Button("撤銷邀請碼", role: .destructive) {
                Haptics.medium()
                revokeInvitation()
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(removalTitle, isPresented: Binding(
            get: { pendingRemoval != nil },
            set: { if !$0 { pendingRemoval = nil } }
        ), titleVisibility: .visible) {
            if let memberID = pendingRemoval {
                Button("移除權限", role: .destructive) {
                    Haptics.medium()
                    remove(memberID: memberID)
                }
            }
            Button("取消", role: .cancel) { pendingRemoval = nil }
        }
    }

    private func createInvitation() {
        Task {
            await store.create(petID: petID, role: selectedRole)
            if store.invitation != nil && store.errorMessage == nil {
                Haptics.success()
            }
        }
    }

    private func revokeInvitation() {
        Task { await store.revokeInvitation(petID: petID) }
    }

    private func changeRole(for member: PetSharingMember) {
        let role = member.canEdit ? "viewer" : "editor"
        Task {
            guard await store.changeMember(petID: petID, memberID: member.id, role: role),
                  mayShowSharing else { return }
            Haptics.selection()
            changedRoles[member.id] = role
        }
    }

    private func remove(memberID: String) {
        Task {
            let changed = await store.changeMember(petID: petID, memberID: memberID, role: "remove")
            guard mayShowSharing else { return }
            if changed {
                removedMembers.insert(memberID)
                if memberID == sessionUserID { dismiss() }
            }
            pendingRemoval = nil
        }
    }

    private func clearSessionAndDismiss() {
        sessionUserID = nil
        pendingRemoval = nil
        removedMembers = []
        changedRoles = [:]
        store.reset()
        dismiss()
    }
}

private struct PetSharingScopeSection: View {
    var body: some View {
        Section {
            Text("共享此毛孩的檔案、看診、開支及提醒。")
                .foregroundStyle(.secondary)
        }
    }
}

private struct PetSharingInvitationSection: View {
    @Binding var role: String
    let invitation: PetSharingInvitation?
    let onCreate: () -> Void
    let onRevoke: () -> Void

    var body: some View {
        Section {
            Picker("成員權限", selection: $role) {
                Text("只可檢視").tag("viewer")
                Text("可以編輯").tag("editor")
            }
            .onChange(of: role) { _, _ in Haptics.selection() }
            Button("建立一次性邀請碼", action: onCreate)
            if let invitation {
                PetSharingInvitationDetails(invitation: invitation)
                    .appReveal()
            }
            Button("撤銷尚未使用的邀請碼", role: .destructive, action: onRevoke)
        } header: {
            Text("邀請家人")
        } footer: {
            Text("邀請碼 24 小時內有效，單次使用；每隻毛孩最多 10 位成員。")
        }
    }
}

private struct PetSharingInvitationDetails: View {
    let invitation: PetSharingInvitation
    @State private var copiedCode = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if invitation.role == "editor" {
                Text("邀請權限：可以編輯")
            } else {
                Text("邀請權限：只可檢視")
            }
            LabeledContent("有效期至") {
                Text(invitation.expiresAt, format: .dateTime.month().day().hour().minute())
            }
            HStack(spacing: 12) {
                Button {
                    Haptics.light()
                    UIPasteboard.general.string = invitation.code
                    copiedCode = true
                    Task {
                        try? await Task.sleep(for: .seconds(1.5))
                        copiedCode = false
                    }
                } label: {
                    Label(
                        copiedCode ? "已複製邀請碼" : "複製邀請碼",
                        systemImage: copiedCode ? "checkmark" : "doc.on.doc"
                    )
                    .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.bordered)
                .appSnappyMotion(value: copiedCode)

                ShareLink(item: invitation.code) {
                    Label("分享邀請碼", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)
            }
        }
    }
}

private struct PetSharingMember: Identifiable {
    let id: String
    let canEdit: Bool
}

private struct PetSharingMembersSection: View {
    let members: [PetSharingMember]
    let onChangeRole: (PetSharingMember) -> Void
    let onRemove: (String) -> Void

    var body: some View {
        Section("家庭成員") {
            Label("你是擁有人", systemImage: "person.crop.circle.badge.checkmark")
            ForEach(members) { member in
                PetSharingMemberRow(
                    member: member,
                    onChangeRole: { onChangeRole(member) },
                    onRemove: { onRemove(member.id) }
                )
                .appListRow()
            }
        }
    }
}

private struct PetSharingMemberRow: View {
    let member: PetSharingMember
    let onChangeRole: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("成員 · \(String(member.id.suffix(6)))")
            PetSharingRoleLabel(canEdit: member.canEdit)
                .font(.caption)
                .foregroundStyle(.secondary)
            Menu("管理權限") {
                if member.canEdit {
                    Button("改為只可檢視", action: onChangeRole)
                } else {
                    Button("改為可以編輯", action: onChangeRole)
                }
                Button("移除權限", role: .destructive, action: onRemove)
            }
        }
    }
}

private struct PetSharingRoleLabel: View {
    let canEdit: Bool

    var body: some View {
        if canEdit { Text("可以編輯") }
        else { Text("只可檢視") }
    }
}

private struct PetSharingMemberAccessSection: View {
    let canEdit: Bool
    let onLeave: () -> Void

    var body: some View {
        Section {
            if canEdit {
                Text("你可以檢視及編輯這隻毛孩的紀錄。")
            } else {
                Text("你可以檢視這隻毛孩的紀錄。")
            }
            Button("退出家庭共享", role: .destructive, action: onLeave)
        }
    }
}

private struct PetSharingErrorSection: View {
    let message: String

    var body: some View {
        Section {
            Label(message, systemImage: "exclamationmark.triangle")
                .foregroundStyle(AppTheme.warning)
        }
    }
}

struct JoinPetCareSharingView: View {
    @ObservedObject private var auth = AuthViewModel.shared
    @State private var store = PetSharingStore()
    @State private var code = ""
    @State private var sessionUserID: String?
    @Environment(\.dismiss) private var dismiss

    private var mayShowInvitation: Bool {
        auth.authState == .signedIn && sessionUserID != nil && auth.user?.uid == sessionUserID
    }

    var body: some View {
        Form {
            if mayShowInvitation {
                PetSharingCodeEntrySection(code: $code) {
                    Haptics.light()
                    Task { await store.inspect(code: code.trimmingCharacters(in: .whitespacesAndNewlines)) }
                }
                if let preview = store.preview {
                    PetSharingPreviewSection(preview: preview) {
                        Haptics.light()
                        Task { await store.accept(code: code.trimmingCharacters(in: .whitespacesAndNewlines)) }
                    }
                    .appReveal()
                }
                if let error = store.errorMessage {
                    PetSharingErrorSection(message: error)
                        .appReveal()
                }
                if store.isBusy { ProgressView("更新家庭共享…") }
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .appMotion(value: store.preview != nil)
        .appMotion(value: store.errorMessage)
        .navigationTitle("加入家庭共享")
        .disabled(store.isBusy || !mayShowInvitation)
        .onAppear { sessionUserID = auth.user?.uid }
        .onChange(of: code) { _, _ in store.clearPreview() }
        .onChange(of: store.joinedPetID) { _, value in
            if value != nil && mayShowInvitation {
                Haptics.success()
                dismiss()
            }
        }
        .onChange(of: auth.user?.uid) { _, _ in clearSessionAndDismiss() }
        .onChange(of: auth.authState) { _, state in
            if state != .signedIn { clearSessionAndDismiss() }
        }
    }

    private func clearSessionAndDismiss() {
        sessionUserID = nil
        code = ""
        store.reset()
        dismiss()
    }
}

private struct PetSharingCodeEntrySection: View {
    @Binding var code: String
    let onInspect: () -> Void

    var body: some View {
        Section {
            TextField("貼上邀請碼", text: $code, axis: .vertical)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("查看邀請", action: onInspect)
                .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        } footer: {
            Text("接納前請確認邀請來自你認識的人。這不會分享你自己的毛孩或聊天。")
        }
    }
}

private struct PetSharingPreviewSection: View {
    let preview: PetSharingPreview
    let onAccept: () -> Void

    var body: some View {
        Section("確認加入") {
            LabeledContent("毛孩", value: preview.name)
            PetSharingRoleLabel(canEdit: preview.role == "editor")
            LabeledContent("有效期至") {
                Text(preview.expiresAt, format: .dateTime.month().day().hour().minute())
            }
            Text("你將可以查看此毛孩的檔案、覆診、開支及提醒。")
            Button("接納邀請", action: onAccept)
        }
    }
}
