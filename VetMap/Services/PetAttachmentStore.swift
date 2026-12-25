import Combine
import Foundation
import PhotosUI
import SwiftUI

#if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import FirebaseStorage
#endif

@MainActor
final class PetAttachmentStore: ObservableObject {
    @Published private(set) var attachments: [PetAttachment] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isWorking = false
    @Published private(set) var canWrite = false
    @Published private(set) var errorMessage: String?
    @Published var previewURL: URL?

    private var petID: String?
    private var userID: String?
    private var generation = 0
    private var editingRequested = false
    private var hasServerAccess = false
    private var previewDirectory: URL?

    #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
    private var authListener: AuthStateDidChangeListenerHandle?
    private var profileListener: ListenerRegistration?
    private var attachmentListener: ListenerRegistration?
    #endif

    func start(petID: String, canEdit: Bool) {
        stop()
        guard previewDirectory == nil else { return }
        self.petID = petID
        editingRequested = canEdit
        errorMessage = nil
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
        guard FirebaseApp.app() != nil else {
            errorMessage = PetAttachmentError.unavailable.localizedDescription
            return
        }
        guard let uid = Auth.auth().currentUser?.uid else {
            errorMessage = PetAttachmentError.signInRequired.localizedDescription
            return
        }
        userID = uid
        let token = generation
        isLoading = true
        authListener = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            let changedID = user?.uid
            Task { @MainActor [weak self] in
                guard let self, Auth.auth().currentUser?.uid == changedID,
                      self.userID != changedID else { return }
                self.stop()
                self.errorMessage = PetAttachmentError.accountChanged.localizedDescription
            }
        }
        let reference = Firestore.firestore().collection("petProfiles").document(petID)
        profileListener = reference.addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
            Task { @MainActor [weak self] in
                guard let self, self.matches(uid: uid, token: token) else { return }
                if error != nil {
                    self.revokeAccess()
                    return
                }
                guard let snapshot, !snapshot.metadata.isFromCache else { return }
                let data = snapshot.data() ?? [:]
                guard data["deletionRequestedAt"] == nil,
                      (data["memberIds"] as? [String])?.contains(uid) == true else {
                    self.revokeAccess()
                    return
                }
                self.hasServerAccess = true
                self.canWrite = self.editingRequested && (data["editorIds"] as? [String])?.contains(uid) == true
                if self.attachmentListener == nil { self.observeAttachments(uid: uid, token: token) }
            }
        }
        #else
        errorMessage = PetAttachmentError.unavailable.localizedDescription
        #endif
    }

    func stop() {
        generation &+= 1
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
        profileListener?.remove()
        attachmentListener?.remove()
        profileListener = nil
        attachmentListener = nil
        if let authListener, FirebaseApp.app() != nil { Auth.auth().removeStateDidChangeListener(authListener) }
        authListener = nil
        #endif
        attachments = []
        userID = nil
        petID = nil
        hasServerAccess = false
        canWrite = false
        isLoading = false
        isWorking = false
        clearPreview()
    }

    func addPhoto(_ item: PhotosPickerItem) async {
        await perform { context in
            guard let photo = try await item.loadTransferable(type: PetAttachmentPhoto.self) else {
                throw PetAttachmentError.unsupportedPhoto
            }
            try self.check(context)
            try await self.upload(photo.payload, context: context)
        }
    }

    func addPDF(at url: URL) async {
        await perform { context in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let payload = try PetAttachmentPayload.pdf(at: url)
            try self.check(context)
            try await self.upload(payload, context: context)
        }
    }

    func reportImportFailure() {
        errorMessage = String(localized: "未能讀取所選檔案，請重新選擇。")
    }

    func preview(_ attachment: PetAttachment) async {
        await perform(requiresEditing: false) { context in
            try attachment.validate(for: context.petID)
            #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
            try await self.requireAccess(context, editing: false)
            let data = try await Storage.storage().reference(withPath: attachment.storagePath)
                .data(maxSize: Int64(PetAttachment.maximumByteCount))
            try self.check(context)
            guard data.count == attachment.byteCount else { throw PetAttachmentError.invalidFile }
            try PetAttachmentPayload.validate(data, contentType: attachment.contentType)
            self.clearPreview()
            guard self.previewDirectory == nil else { return }
            let directory = FileManager.default.temporaryDirectory
                .appendingPathComponent("VetMapPrivateAttachments", isDirectory: true)
                .appendingPathComponent(UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                    attributes: [.protectionKey: FileProtectionType.complete])
            self.previewDirectory = directory
            var fileURL = directory.appendingPathComponent(attachment.fileName)
            try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try fileURL.setResourceValues(values)
            try self.check(context)
            self.previewURL = fileURL
            #else
            throw PetAttachmentError.unavailable
            #endif
        }
    }

    func remove(_ attachment: PetAttachment) async {
        await perform { context in
            try attachment.validate(for: context.petID)
            #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
            try await self.requireAccess(context, editing: true)
            do {
                try await Storage.storage().reference(withPath: attachment.storagePath).delete()
            } catch {
                guard (error as NSError).code == StorageErrorCode.objectNotFound.rawValue else { throw error }
            }
            try self.check(context)
            try await Firestore.firestore().collection("petProfiles").document(context.petID)
                .collection("attachments").document(attachment.id).delete()
            try self.check(context)
            self.clearPreview()
            #else
            throw PetAttachmentError.unavailable
            #endif
        }
    }

    func clearPreview() {
        previewURL = nil
        guard let directory = previewDirectory else { return }
        do {
            if FileManager.default.fileExists(atPath: directory.path) { try FileManager.default.removeItem(at: directory) }
            previewDirectory = nil
        } catch {
            errorMessage = String(localized: "未能清除私人預覽暫存檔；請關閉 VetMap 後重新開啟。")
        }
    }

    private struct Session {
        let uid: String
        let petID: String
        let generation: Int
    }

    private func perform(requiresEditing: Bool = true, operation: (Session) async throws -> Void) async {
        guard !isWorking else { return }
        guard let userID, let petID else {
            errorMessage = PetAttachmentError.signInRequired.localizedDescription
            return
        }
        guard hasServerAccess, !requiresEditing || canWrite else {
            errorMessage = PetAttachmentError.notAllowed.localizedDescription
            return
        }
        let context = Session(uid: userID, petID: petID, generation: generation)
        isWorking = true
        errorMessage = nil
        defer { if context.generation == generation { isWorking = false } }
        do {
            try check(context)
            try await operation(context)
        } catch {
            guard context.generation == generation else { return }
            if let attachmentError = error as? PetAttachmentError {
                errorMessage = attachmentError.localizedDescription
            } else {
                errorMessage = String(localized: "未能完成附件操作。請確認網絡及分享權限後重試。")
            }
        }
    }

    private func check(_ context: Session) throws {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
        guard matches(uid: context.uid, token: context.generation), petID == context.petID else {
            throw PetAttachmentError.accountChanged
        }
        #else
        throw PetAttachmentError.unavailable
        #endif
    }

    private func upload(_ payload: PetAttachmentPayload, context: Session) async throws {
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
        try await requireAccess(context, editing: true)
        let id = UUID().uuidString
        let path = "petProfiles/\(context.petID)/attachments/\(id)/\(payload.fileName)"
        let attachment = PetAttachment(id: id, petID: context.petID, fileName: payload.fileName,
                                       contentType: payload.contentType, byteCount: payload.data.count,
                                       storagePath: path, createdBy: context.uid, createdAt: Date())
        try attachment.validate(for: context.petID)
        let reference = Storage.storage().reference(withPath: path)
        let document = Firestore.firestore().collection("petProfiles").document(context.petID)
            .collection("attachments").document(id)
        let metadata = StorageMetadata()
        metadata.contentType = payload.contentType
        metadata.cacheControl = "private, no-store"
        _ = try await reference.putDataAsync(payload.data, metadata: metadata)
        try check(context)
        do {
            try await requireAccess(context, editing: true)
            try await document.setData(Firestore.Encoder().encode(attachment))
            try check(context)
        } catch {
            guard matches(uid: context.uid, token: context.generation) else { throw PetAttachmentError.accountChanged }
            let writeError = error
            do {
                let saved = try await document.getDocument(source: .server)
                try check(context)
                if saved.exists {
                    let stored = try saved.data(as: PetAttachment.self)
                    guard stored.id == attachment.id, stored.storagePath == attachment.storagePath,
                          stored.createdBy == attachment.createdBy, stored.byteCount == attachment.byteCount,
                          stored.contentType == attachment.contentType else { throw PetAttachmentError.uploadIncomplete }
                    return
                }
                try await reference.delete()
            } catch {
                throw PetAttachmentError.uploadIncomplete
            }
            throw writeError
        }
        #else
        throw PetAttachmentError.unavailable
        #endif
    }

    #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore) && canImport(FirebaseStorage)
    private func matches(uid: String, token: Int) -> Bool {
        generation == token && userID == uid && FirebaseApp.app() != nil && Auth.auth().currentUser?.uid == uid
    }

    private func requireAccess(_ context: Session, editing: Bool) async throws {
        try check(context)
        let snapshot = try await Firestore.firestore().collection("petProfiles").document(context.petID).getDocument(source: .server)
        try check(context)
        let data = snapshot.data() ?? [:]
        guard data["deletionRequestedAt"] == nil,
              (data["memberIds"] as? [String])?.contains(context.uid) == true,
              !editing || (data["editorIds"] as? [String])?.contains(context.uid) == true else {
            throw PetAttachmentError.notAllowed
        }
    }

    private func observeAttachments(uid: String, token: Int) {
        guard let petID else { return }
        attachmentListener = Firestore.firestore().collection("petProfiles").document(petID)
            .collection("attachments").order(by: "createdAt", descending: true)
            .addSnapshotListener(includeMetadataChanges: true) { [weak self] snapshot, error in
                Task { @MainActor [weak self] in
                    guard let self, self.matches(uid: uid, token: token), self.hasServerAccess else { return }
                    if error != nil {
                        self.revokeAccess()
                        return
                    }
                    guard let snapshot, !snapshot.metadata.isFromCache else { return }
                    self.isLoading = false
                    do {
                        self.attachments = try snapshot.documents.map { document in
                            let attachment = try document.data(as: PetAttachment.self)
                            try attachment.validate(for: petID)
                            guard attachment.id == document.documentID else { throw PetAttachmentError.invalidFile }
                            return attachment
                        }
                    } catch {
                        self.attachments = []
                        self.errorMessage = PetAttachmentError.invalidFile.localizedDescription
                    }
                }
            }
    }

    private func revokeAccess() {
        stop()
        errorMessage = PetAttachmentError.notAllowed.localizedDescription
    }
    #endif
}
