//
//  ImageViewer.swift
//  Lumi
//
//  A created image, full screen: pinch to zoom, share, save to Photos, use the
//  description again, delete.
//

import Localize_Swift
import SwiftUI
import UIKit

struct ImageViewer: View {

    let imageID: UUID

    @Environment(ImageStore.self) private var store
    @Environment(AppRouter.self) private var router
    @Environment(ToastCenter.self) private var toasts
    @Environment(\.haptics) private var haptics

    @State private var zoom: CGFloat = 1
    @State private var shown = false

    var body: some View {
        ZStack {
            AppColor.splash.ignoresSafeArea()

            if let meta = store.image(id: imageID), let picture = store.picture(for: imageID) {
                VStack(spacing: AppSpacing.md) {
                    HStack {
                        CircleIconButton(systemName: "xmark", accessibilityKey: "common.close") { router.dismissFullScreen() }
                        Spacer()
                        ShareLink(item: Image(uiImage: picture), preview: SharePreview(meta.prompt, image: Image(uiImage: picture))) {
                            CircleIconLabel(systemName: "square.and.arrow.up")
                        }
                    }
                    .padding(.horizontal, AppSpacing.md)

                    Spacer(minLength: 0)

                    Image(uiImage: picture)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
                        .scaleEffect(zoom * (shown ? 1 : 0.9))
                        .opacity(shown ? 1 : 0)
                        .gesture(
                            MagnifyGesture()
                                .onChanged { value in zoom = max(1, min(value.magnification, 4)) }
                                .onEnded { _ in withAnimation(AppAnimation.bouncy) { zoom = 1 } }
                        )
                        .padding(.horizontal, AppSpacing.md)

                    Text(meta.prompt)
                        .font(AppFont.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .padding(.horizontal, AppSpacing.xl)

                    Spacer(minLength: 0)

                    HStack(spacing: AppSpacing.xl) {
                        action(symbol: "square.and.arrow.down", key: "images.save") { save(picture) }
                        action(symbol: "arrow.triangle.2.circlepath", key: "images.again") {
                            router.dismissFullScreen()
                            router.open(.images)
                            NotificationCenter.default.post(name: .lumiImagePromptPrefill, object: meta.prompt)
                        }
                        action(symbol: "flag", key: "report.action") {
                            // A sheet can't open over this cover: close it first.
                            router.dismissFullScreen()
                            Task {
                                try? await Task.sleep(for: .seconds(0.45))
                                router.present(.report(.image(id: imageID)))
                            }
                        }
                        action(symbol: "trash", key: "common.delete", tint: AppColor.danger) {
                            router.dismissFullScreen()
                            store.delete(imageID)
                            toasts.show("toast.image_deleted", symbol: "trash.fill", style: .info)
                        }
                    }
                    .padding(.bottom, AppSpacing.lg)
                }
            }
        }
        .onAppear { withAnimation(AppAnimation.bouncy) { shown = true } }
    }

    private func action(symbol: String, key: String, tint: Color = AppColor.textPrimary, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: Responsive.size(20), weight: .medium))
                    .foregroundStyle(tint)
                    .frame(width: Responsive.size(54), height: Responsive.size(54))
                    .background(AppColor.surfaceRaised, in: Circle())
                Text(key.localized())
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
        .buttonStyle(PressableStyle(pressedScale: 0.9))
    }

    private func save(_ picture: UIImage) {
        UIImageWriteToSavedPhotosAlbum(picture, nil, nil, nil)
        haptics.play(.success)
        toasts.show("toast.image_saved", symbol: "photo.badge.checkmark")
    }
}
