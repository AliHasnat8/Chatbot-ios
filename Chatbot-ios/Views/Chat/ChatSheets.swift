//
//  ChatSheets.swift
//  Lumi
//
//  Small sheets of the chat: the "+" quick actions and renaming a chat.
//

import Localize_Swift
import PhotosUI
import SwiftUI
import UIKit

/// The composer's "+" sheet: Camera, Photos and Files on top (their text is
/// read on the device and added to the message), then quick actions.
struct ComposerActionsSheet: View {

    @Environment(AppRouter.self) private var router
    @Environment(ChatController.self) private var chat

    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showsFiles = false
    @State private var showsCamera = false

    private var cameraAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            HStack(spacing: AppSpacing.xs) {
                sourceTile(symbol: "camera", key: "attach.camera", index: 0) { showsCamera = true }
                    .disabled(!cameraAvailable)
                    .opacity(cameraAvailable ? 1 : 0.4)
                PhotosPicker(selection: $photoItems, maxSelectionCount: 3, matching: .images) {
                    tileLabel(symbol: "photo.on.rectangle", key: "attach.photos")
                }
                .buttonStyle(PressableStyle(pressedScale: 0.94))
                .entrance(.pop(from: 0.8), delay: 0.05)
                sourceTile(symbol: "folder", key: "attach.files", index: 2) { showsFiles = true }
            }
            .padding(.top, AppSpacing.xl)

            Text("attach.note".localized())
                .font(AppFont.caption)
                .foregroundStyle(AppColor.textTertiary)
                .padding(.horizontal, AppSpacing.xxs)

            VStack(spacing: 0) {
                actionRow(symbol: "wand.and.stars", key: "images.create_in_chat", subtitleKey: "actions.images.subtitle", index: 0) {
                    router.dismissSheet()
                    chat.startImageMode()
                }
                actionRow(symbol: "waveform", key: "space.voice", subtitleKey: "actions.voice.subtitle", index: 0) {
                    router.present(.voiceMode)
                }
                actionRow(symbol: "calendar", key: "space.calendar", subtitleKey: "actions.calendar.subtitle", index: 1) {
                    router.dismissSheet()
                    router.open(.calendar)
                }
                actionRow(symbol: "square.grid.2x2", key: "space.ideas", subtitleKey: "actions.ideas.subtitle", index: 2) {
                    router.dismissSheet()
                    router.open(.ideas)
                }
                actionRow(symbol: "target", key: "space.goals", subtitleKey: "actions.goals.subtitle", index: 3) {
                    router.dismissSheet()
                    router.open(.goals)
                }
            }
            .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))

            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppSpacing.md)
        .fileImporter(isPresented: $showsFiles, allowedContentTypes: AttachmentReader.readableTypes, allowsMultipleSelection: true) { result in
            if case let .success(urls) = result {
                urls.prefix(3).forEach { chat.attachFile(at: $0) }
                router.dismissSheet()
            }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker { data in
                chat.attachImage(data, name: "attach.camera_name".localized())
                router.dismissSheet()
            }
            .ignoresSafeArea()
        }
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            Task {
                for (index, item) in items.enumerated() {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        let name = items.count > 1 ? String(format: "attach.photo_numbered".localized(), index + 1) : "attach.photo_name".localized()
                        chat.attachImage(data, name: name)
                    }
                }
                router.dismissSheet()
            }
        }
    }

    private func sourceTile(symbol: String, key: String, index: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) { tileLabel(symbol: symbol, key: key) }
            .buttonStyle(PressableStyle(pressedScale: 0.94))
            .entrance(.pop(from: 0.8), delay: Double(index) * 0.05)
    }

    private func tileLabel(symbol: String, key: String) -> some View {
        VStack(spacing: AppSpacing.xs) {
            Image(systemName: symbol)
                .font(.system(size: Responsive.size(22), weight: .regular))
                .foregroundStyle(AppColor.textPrimary)
            Text(key.localized())
                .font(AppFont.subheadlineMedium)
                .foregroundStyle(AppColor.textPrimary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: Responsive.size(88))
        .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
    }

    private func actionRow(symbol: String, key: String, subtitleKey: String, index: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.md) {
                Image(systemName: symbol)
                    .font(.system(size: Responsive.size(18), weight: .regular))
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(width: Responsive.size(26))
                VStack(alignment: .leading, spacing: 1) {
                    Text(key.localized())
                        .font(AppFont.bodyMedium)
                        .foregroundStyle(AppColor.textPrimary)
                    Text(subtitleKey.localized())
                        .font(AppFont.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.forward")
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98))
        .entrance(.slideUp(distance: 12), delay: 0.12 + Double(index) * 0.04)
    }
}

/// The camera, for photographing a document or a note.
struct CameraPicker: UIViewControllerRepresentable {

    let onPhoto: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker

        init(parent: CameraPicker) {
            self.parent = parent
        }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage, let data = image.jpegData(compressionQuality: 0.9) {
                parent.onPhoto(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

/// Rename a conversation.
struct RenameConversationSheet: View {

    let conversationID: UUID

    @Environment(AppRouter.self) private var router
    @Environment(ConversationStore.self) private var store
    @Environment(ToastCenter.self) private var toasts

    @State private var title = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.md) {
            Text("chat.rename".localized())
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textPrimary)
                .padding(.top, AppSpacing.xl)

            TextField("", text: $title, prompt: Text("chat.rename.placeholder".localized()).foregroundStyle(AppColor.textTertiary))
                .font(AppFont.body)
                .foregroundStyle(AppColor.textPrimary)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(save)
                .padding(.horizontal, AppSpacing.md)
                .frame(height: Responsive.size(50))
                .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.md, style: .continuous))

            PrimaryButton(title: "common.save".localized(), action: save)
                .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, AppSpacing.lg)
        .onAppear {
            title = store.conversation(id: conversationID)?.title ?? ""
            focused = true
        }
    }

    private func save() {
        store.rename(conversationID, to: title)
        router.dismissSheet()
        toasts.show("toast.renamed", symbol: "pencil.circle.fill")
    }
}
