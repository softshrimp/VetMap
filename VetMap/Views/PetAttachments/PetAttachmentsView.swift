import PhotosUI
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct PetAttachmentsView: View {
    @Environment(\.colorScheme) private var colorScheme
    let petID: String
    let canEdit: Bool
    @StateObject private var store = PetAttachmentStore()
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showsPDFImporter = false
    @State private var pendingDeletion: PetAttachment?
    @State private var showsDeletionConfirmation = false

    var body: some View {
        List {
            PetAttachmentPrivacySection(canEdit: canEdit)
            PetAttachmentActionsSection(store: store, selectedPhoto: $selectedPhoto, showsPDFImporter: $showsPDFImporter)
            if let message = store.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.warning)
                    .appBanner()
            }
            if store.isLoading && store.attachments.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        ShimmerRow()
                        ShimmerRow()
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }
                .accessibilityLabel("正在載入私人附件…")
                .appReveal()
            }
            if store.isWorking {
                ProgressView("正在處理附件…")
                    .appBanner()
            }
            Section("相片及文件") {
                ForEach(Array(store.attachments.enumerated()), id: \.element.id) { index, attachment in
                    PetAttachmentRow(attachment: attachment, canEdit: store.canWrite,
                                     isWorking: store.isWorking,
                                     preview: {
                                         Haptics.light()
                                         Task { await store.preview(attachment) }
                                     },
                                     remove: {
                                         Haptics.warning()
                                         pendingDeletion = attachment
                                         showsDeletionConfirmation = true
                                     })
                    .appStaggeredEntrance(index: index)
                    .appListRow()
                }
                if store.attachments.isEmpty && !store.isLoading {
                    Text("未有附件。你可保存收據、報告副本或照顧相片。")
                        .foregroundStyle(.secondary)
                        .appReveal()
                }
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appMotion(value: store.attachments.map(\.id))
        .appMotion(value: store.isLoading)
        .appMotion(value: store.isWorking)
        .appMotion(value: store.errorMessage)
        .navigationTitle("私人附件")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("重新載入附件", systemImage: "arrow.clockwise") {
                    Haptics.light()
                    store.start(petID: petID, canEdit: canEdit)
                }
                .disabled(store.isWorking)
            }
        }
        .task(id: petID) { store.start(petID: petID, canEdit: canEdit) }
        .task(id: selectedPhoto) {
            guard let selectedPhoto else { return }
            await store.addPhoto(selectedPhoto)
            self.selectedPhoto = nil
        }
        .onChange(of: canEdit) { store.start(petID: petID, canEdit: canEdit) }
        .fileImporter(isPresented: $showsPDFImporter, allowedContentTypes: [.pdf]) { result in
            switch result {
            case .success(let url): Task { await store.addPDF(at: url) }
            case .failure: store.reportImportFailure()
            }
        }
        .quickLookPreview($store.previewURL)
        .onChange(of: store.previewURL) { if store.previewURL == nil { store.clearPreview() } }
        .confirmationDialog("刪除這份私人附件？", isPresented: $showsDeletionConfirmation, titleVisibility: .visible) {
            Button("刪除附件", role: .destructive) {
                Haptics.medium()
                if let pendingDeletion { Task { await store.remove(pendingDeletion) } }
                pendingDeletion = nil
            }
            Button("取消", role: .cancel) { pendingDeletion = nil }
        } message: {
            Text("所有獲邀家人都將無法再存取這份附件。已另行分享的副本不會被刪除。")
        }
        .onDisappear {
            selectedPhoto = nil
            pendingDeletion = nil
            showsPDFImporter = false
            store.stop()
        }
    }
}

private struct PetAttachmentPrivacySection: View {
    let canEdit: Bool

    var body: some View {
        if !canEdit {
            Section {
                Label("你目前只有檢視權限", systemImage: "eye")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
    }
}

private struct PetAttachmentActionsSection: View {
    @ObservedObject var store: PetAttachmentStore
    @Binding var selectedPhoto: PhotosPickerItem?
    @Binding var showsPDFImporter: Bool

    var body: some View {
        Section {
            if store.canWrite {
                PhotosPicker(selection: $selectedPhoto, matching: .images, preferredItemEncoding: .current) {
                    Label("加入相片", systemImage: "photo.badge.plus")
                }
                Button("加入 PDF 文件", systemImage: "doc.badge.plus") {
                    Haptics.light()
                    showsPDFImporter = true
                }
            }
            Text("支援相片及 PDF（上限 10 MB）")
                .font(.footnote).foregroundStyle(.secondary)
        }
        .disabled(store.isWorking)
        .appSnappyMotion(value: store.isWorking)
    }
}

private struct PetAttachmentRow: View {
    let attachment: PetAttachment
    let canEdit: Bool
    let isWorking: Bool
    let preview: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: preview) {
                HStack(spacing: 12) {
                    Image(systemName: attachment.isPDF ? "doc.richtext" : "photo")
                        .foregroundStyle(AppTheme.primary)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(attachment.fileName).foregroundStyle(.primary)
                        Text(attachment.createdAt, format: .dateTime.year().month().day())
                            .font(.caption).foregroundStyle(.secondary)
                        Text(Int64(attachment.byteCount), format: .byteCount(style: .file))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "eye").foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            if canEdit { Button("刪除附件", role: .destructive, action: remove).font(.caption) }
        }
        .disabled(isWorking)
        .padding(.vertical, 4)
    }
}
