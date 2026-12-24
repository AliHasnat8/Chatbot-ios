//
//  LumiAvatar.swift
//  Lumi
//
//  A still picture of Lumi, rendered once from the 3D model and cached, for
//  small spots (sidebar, menus, the top bar) where a live 3D view would be
//  wasteful.
//

import Metal
import SceneKit
import SwiftUI
import UIKit

enum LumiSnapshot {

    private static var cache: [String: UIImage] = [:]

    /// Lumi rendered at `points` × `scale`, in the given appearance.
    static func image(points: CGFloat, scale: CGFloat, style: UIUserInterfaceStyle) -> UIImage? {
        let key = "\(Int(points))@\(Int(scale))-\(style.rawValue)"
        if let cached = cache[key] { return cached }
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }

        var image: UIImage?
        UITraitCollection(userInterfaceStyle: style).performAsCurrent {
            let rig = LumiRig(reduceMotion: true)
            rig.cameraNode.position = SCNVector3(0, 0.05, 6.4)
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = rig.scene
            renderer.pointOfView = rig.cameraNode
            let pixels = CGSize(width: points * scale, height: points * scale)
            image = renderer.snapshot(atTime: 0, with: pixels, antialiasingMode: .multisampling4X)
        }
        if let image { cache[key] = image }
        return image
    }
}

/// Lumi as a small still image.
struct LumiAvatar: View {

    var size: CGFloat

    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
            }
        }
        .frame(width: size, height: size)
        .task(id: colorScheme) {
            let style: UIUserInterfaceStyle = colorScheme == .dark ? .dark : .light
            let rendered = LumiSnapshot.image(points: size, scale: displayScale, style: style)
            withAnimation(AppAnimation.standard) { image = rendered }
        }
        .accessibilityHidden(true)
    }
}
