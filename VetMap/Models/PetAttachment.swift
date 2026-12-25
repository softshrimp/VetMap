import CoreTransferable
import Foundation
import ImageIO
import UniformTypeIdentifiers

struct PetAttachment: Codable, Equatable, Identifiable {
    static let maximumByteCount = 10 * 1024 * 1024
    static let contentTypes = ["application/pdf", "image/jpeg", "image/png", "image/heic", "image/heif", "image/webp"]

    let id: String
    let petID: String
    let fileName: String
    let contentType: String
    let byteCount: Int
    let storagePath: String
    let createdBy: String
    let createdAt: Date

    var isPDF: Bool { contentType == "application/pdf" }

    func validate(for expectedPetID: String) throws {
        guard petID == expectedPetID,
              !id.isEmpty, !id.contains("/"),
              !fileName.isEmpty, fileName.count <= 120,
              fileName != ".", fileName != "..",
              !fileName.contains("/"), !fileName.contains("\\"),
              Self.contentTypes.contains(contentType),
              (1...Self.maximumByteCount).contains(byteCount),
              storagePath == "petProfiles/\(petID)/attachments/\(id)/\(fileName)" else {
            throw PetAttachmentError.invalidFile
        }
    }
}

struct PetAttachmentPayload: Sendable {
    let data: Data
    let fileName: String
    let contentType: String

    static func photo(at url: URL) throws -> Self {
        let data = try boundedData(at: url)
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let identifier = CGImageSourceGetType(source),
              let type = UTType(identifier as String),
              let contentType = type.preferredMIMEType,
              PetAttachment.contentTypes.contains(contentType),
              contentType.hasPrefix("image/"),
              let fileExtension = type.preferredFilenameExtension else {
            throw PetAttachmentError.unsupportedPhoto
        }
        return Self(data: data, fileName: "photo.\(fileExtension)", contentType: contentType)
    }

    static func pdf(at url: URL) throws -> Self {
        let data = try boundedData(at: url)
        guard data.starts(with: Data("%PDF-".utf8)) else { throw PetAttachmentError.invalidPDF }
        let originalName = url.deletingPathExtension().lastPathComponent
        let name = String(String.UnicodeScalarView(originalName.unicodeScalars.filter {
            !CharacterSet.controlCharacters.contains($0) && $0 != "/" && $0 != "\\" && $0 != ":"
        }.prefix(100)))
        let base = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return Self(data: data, fileName: "\(base.isEmpty ? "document" : base).pdf", contentType: "application/pdf")
    }

    static func validate(_ data: Data, contentType: String) throws {
        guard !data.isEmpty, data.count <= PetAttachment.maximumByteCount else { throw PetAttachmentError.fileTooLarge }
        if contentType == "application/pdf" {
            guard data.starts(with: Data("%PDF-".utf8)) else { throw PetAttachmentError.invalidPDF }
        } else {
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let identifier = CGImageSourceGetType(source),
                  let type = UTType(identifier as String),
                  type.preferredMIMEType == contentType else { throw PetAttachmentError.invalidFile }
        }
    }

    private static func boundedData(at url: URL) throws -> Data {
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let size = values.fileSize,
              size > 0, size <= PetAttachment.maximumByteCount else { throw PetAttachmentError.fileTooLarge }
        let data = try Data(contentsOf: url)
        guard !data.isEmpty, data.count <= PetAttachment.maximumByteCount else { throw PetAttachmentError.fileTooLarge }
        return data
    }
}

struct PetAttachmentPhoto: Transferable, Sendable {
    let payload: PetAttachmentPayload

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .image) { file in
            Self(payload: try PetAttachmentPayload.photo(at: file.file))
        }
    }
}

enum PetAttachmentError: LocalizedError {
    case unavailable, signInRequired, accountChanged, notAllowed
    case invalidFile, unsupportedPhoto, invalidPDF, fileTooLarge, uploadIncomplete

    var errorDescription: String? {
        switch self {
        case .unavailable: String(localized: "暫時未能連接私人附件服務，請稍後再試。")
        case .signInRequired: String(localized: "請先登入，才可開啟私人附件。")
        case .accountChanged: String(localized: "登入帳戶已更改，請返回寵物清單重新開啟附件。")
        case .notAllowed: String(localized: "沒有存取附件的權限，或家人分享權限已更改。")
        case .invalidFile: String(localized: "附件資料不完整或格式不受支援，未有開啟檔案。")
        case .unsupportedPhoto: String(localized: "請選擇 JPEG、PNG、HEIC、HEIF 或 WebP 相片。")
        case .invalidPDF: String(localized: "這個檔案不是有效的 PDF，請重新選擇。")
        case .fileTooLarge: String(localized: "附件不可為空白，每份最多 10 MiB。")
        case .uploadIncomplete: String(localized: "未能完成附件儲存；部分上載內容可能需要稍後清理。請稍後再試。")
        }
    }
}
