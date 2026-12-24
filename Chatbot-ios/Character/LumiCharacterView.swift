//
//  LumiCharacterView.swift
//  Lumi
//
//  Lumi in a SwiftUI view: a transparent SceneKit view showing `LumiRig`.
//  Change `mood` and Lumi animates into it; tap Lumi and it bounces.
//

import SceneKit
import SwiftUI
import UIKit

struct LumiCharacterView: UIViewRepresentable {

    var mood: LumiMood = .idle
    /// Tapping Lumi makes it bounce and calls this.
    var onPoke: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeCoordinator() -> Coordinator {
        Coordinator(rig: LumiRig(reduceMotion: reduceMotion))
    }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.scene = context.coordinator.rig.scene
        view.pointOfView = context.coordinator.rig.cameraNode
        view.backgroundColor = .clear
        view.isOpaque = false
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.autoenablesDefaultLighting = false
        view.allowsCameraControl = false
        view.isPlaying = true
        view.isAccessibilityElement = true
        view.accessibilityTraits = .image

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap))
        view.addGestureRecognizer(tap)

        context.coordinator.rig.setMood(mood)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        context.coordinator.onPoke = onPoke
        context.coordinator.rig.setMood(mood)
        view.accessibilityLabel = AppSettings.shared.assistantName
    }

    static func dismantleUIView(_ view: SCNView, coordinator: Coordinator) {
        view.isPlaying = false
        view.scene = nil
    }

    final class Coordinator: NSObject {
        let rig: LumiRig
        var onPoke: (() -> Void)?

        init(rig: LumiRig) {
            self.rig = rig
        }

        @objc func handleTap() {
            rig.poke()
            onPoke?()
        }
    }
}

/// Lumi standing on a soft glowing disc, for hero spots (splash, onboarding,
/// empty chat, voice mode, paywall).
struct LumiStage: View {

    var mood: LumiMood
    var glows = true
    var onPoke: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glowing = false

    var body: some View {
        ZStack {
            if glows {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [AppColor.lumiGlow.opacity(0.35), AppColor.lumiGlow.opacity(0)],
                            center: .center, startRadius: 0, endRadius: 160
                        )
                    )
                    .scaleEffect(glowing ? 1.08 : 0.92)
                    .opacity(mood == .thinking || mood == .listening ? 1 : 0.75)
                    .animation(AppAnimation.gentle, value: mood)
            }
            LumiCharacterView(mood: mood, onPoke: onPoke)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) { glowing = true }
        }
    }
}
