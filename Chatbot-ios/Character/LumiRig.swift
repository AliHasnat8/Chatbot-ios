//
//  LumiRig.swift
//  Lumi
//
//  Lumi in 3D (SceneKit): the scene, lights, camera, the character itself and
//  every mood's motion.
//
//  ── The model ─────────────────────────────────────────────────────────────
//  If the designer's model `Lumi.usdz` is in the app bundle it is used: it is
//  centred and scaled to fit, its own animations loop, and the moods move it
//  as a whole (float, sway, lean, jump). Until then a stand-in is built from
//  shapes: a glowing orb with eyes, cheeks, a smile, two floating hands and an
//  antenna light, so every screen works and looks finished today.
//  See `Docs/Lumi-3D-Character-Brief.md`.
//

import OSLog
@preconcurrency import SceneKit
import UIKit

final class LumiRig {

    let scene = SCNScene()
    let cameraNode = SCNNode()

    /// Floats and jumps.
    private let root = SCNNode()
    /// Sways, leans and squashes.
    private let body = SCNNode()
    /// Eyes, mouth and cheeks; rotating it makes Lumi look around.
    private let face = SCNNode()
    private var eyes: [SCNNode] = []
    /// Left, right.
    private var hands: [SCNNode] = []
    private var mouth: SCNNode?
    private var bulbMaterial: SCNMaterial?
    private var bodyMaterial: SCNMaterial?
    private let shadow = SCNNode()

    private(set) var usesDesignerModel = false
    /// The body's resting scale (the stand-in is slightly squat).
    private var restScale = SCNVector3(1, 1, 1)
    private(set) var mood: LumiMood?
    private let reduceMotion: Bool

    private static let eyeDepth: Float = 0.55
    private static let handRest: [SCNVector3] = [SCNVector3(-1.16, -0.34, 0.18), SCNVector3(1.16, -0.34, 0.18)]

    init(reduceMotion: Bool) {
        self.reduceMotion = reduceMotion
        scene.background.contents = UIColor.clear
        setUpCamera()
        setUpLights()
        scene.rootNode.addChildNode(root)
        root.addChildNode(body)
        if !loadDesignerModel() { buildStandIn() }
        setUpShadow()
        startFloating()
    }

    // MARK: - Moods

    func setMood(_ newMood: LumiMood) {
        guard newMood != mood else { return }
        mood = newMood
        stopMoodActions()
        returnToRestPose()

        switch newMood {
        case .idle: startIdle()
        case .wave: wave()
        case .thinking: think()
        case .happy: celebrate()
        case .listening: listen()
        case .talking: talk()
        }
    }

    /// A quick squash-and-bounce when Lumi is tapped, on top of any mood.
    func poke() {
        guard !reduceMotion else { return }
        let squashed = SCNVector3(1.14 * restScale.x, 0.8 * restScale.y, 1.14 * restScale.z)
        let stretched = SCNVector3(0.94 * restScale.x, 1.1 * restScale.y, 0.94 * restScale.z)
        let squash = LumiActions.scale(from: restScale, to: squashed, duration: 0.09)
        let stretch = LumiActions.scale(from: squashed, to: stretched, duration: 0.12)
        let settle = LumiActions.scale(from: stretched, to: restScale, duration: 0.22)
        body.runAction(.sequence([squash, stretch, settle]), forKey: "poke")
        let hop = SCNAction.sequence([
            .moveBy(x: 0, y: 0.25, z: 0, duration: 0.14).easedOut(),
            .moveBy(x: 0, y: -0.25, z: 0, duration: 0.18).easedIn()
        ])
        root.runAction(hop, forKey: "hop")
        squint(for: 0.5)
    }

    // MARK: - Mood motion

    private func startIdle() {
        if !reduceMotion {
            let sway = SCNAction.sequence([
                .rotateTo(x: 0, y: 0.16, z: 0.035, duration: 2.3, usesShortestUnitArc: true).easedInOut(),
                .rotateTo(x: 0, y: -0.16, z: -0.035, duration: 2.3, usesShortestUnitArc: true).easedInOut()
            ])
            body.runAction(.repeatForever(sway), forKey: "mood")

            let lookRight: SCNAction = .rotateTo(x: -0.05, y: 0.22, z: 0, duration: 0.35, usesShortestUnitArc: true).easedInOut()
            let lookLeft: SCNAction = .rotateTo(x: 0.04, y: -0.2, z: 0, duration: 0.35, usesShortestUnitArc: true).easedInOut()
            let lookAhead: SCNAction = .rotateTo(x: 0, y: 0, z: 0, duration: 0.35, usesShortestUnitArc: true).easedInOut()
            let lookBack: SCNAction = .rotateTo(x: 0, y: 0, z: 0, duration: 0.35, usesShortestUnitArc: true).easedInOut()
            let pauseLong: SCNAction = .wait(duration: 3.5, withRange: 2)
            let pauseShort: SCNAction = .wait(duration: 3, withRange: 2)
            let look = SCNAction.sequence([
                pauseLong, lookRight, .wait(duration: 1.1), lookAhead,
                pauseShort, lookLeft, .wait(duration: 0.9), lookBack
            ])
            face.runAction(.repeatForever(look), forKey: "mood")

            for (index, hand) in hands.enumerated() {
                let drift = SCNAction.sequence([
                    .moveBy(x: 0, y: 0.06, z: 0, duration: 1.1 + Double(index) * 0.2).easedInOut(),
                    .moveBy(x: 0, y: -0.06, z: 0, duration: 1.1 + Double(index) * 0.2).easedInOut()
                ])
                hand.runAction(.repeatForever(drift), forKey: "mood")
            }
        }
        startBlinking()
        pulseBulb(low: 0.55, high: 0.95, period: 2.2)
    }

    private func wave() {
        startBlinking()
        pulseBulb(low: 0.7, high: 1.1, period: 1.2)
        guard hands.count == 2 else {
            // Designer model: a friendly hop and tilt instead.
            let tilt = SCNAction.sequence([
                .rotateTo(x: 0, y: 0, z: -0.14, duration: 0.25).easedOut(),
                .rotateTo(x: 0, y: 0, z: 0.1, duration: 0.3).easedInOut(),
                .rotateTo(x: 0, y: 0, z: 0, duration: 0.3).easedInOut()
            ])
            body.runAction(.sequence([tilt, .run { [weak self] _ in DispatchQueue.main.async { self?.resumeIdleLater() } }]), forKey: "mood")
            return
        }

        let right = hands[1]
        let raise = SCNAction.move(to: SCNVector3(1.02, 0.52, 0.32), duration: 0.3).easedOut()
        let shake = SCNAction.sequence([
            .moveBy(x: -0.16, y: 0.05, z: 0, duration: 0.15).easedInOut(),
            .moveBy(x: 0.16, y: -0.05, z: 0, duration: 0.15).easedInOut()
        ])
        let lower = SCNAction.move(to: Self.handRest[1], duration: 0.35).easedInOut()
        right.runAction(.sequence([raise, .repeat(shake, count: 3), lower]), forKey: "mood")

        let tilt = SCNAction.sequence([
            .rotateTo(x: 0, y: 0.12, z: -0.12, duration: 0.3).easedOut(),
            .wait(duration: 0.9),
            .rotateTo(x: 0, y: 0, z: 0, duration: 0.35).easedInOut(),
            .run { [weak self] _ in DispatchQueue.main.async { self?.resumeIdleLater() } }
        ])
        body.runAction(tilt, forKey: "mood")
        squint(for: 1.3)
    }

    private func think() {
        startBlinking()
        pulseBulb(low: 0.4, high: 1.8, period: 0.5)
        guard !reduceMotion else { return }

        face.runAction(.rotateTo(x: -0.2, y: 0.24, z: 0, duration: 0.4, usesShortestUnitArc: true).easedOut(), forKey: "mood")
        let ponder = SCNAction.sequence([
            .rotateTo(x: 0, y: 0.08, z: 0.09, duration: 1.4, usesShortestUnitArc: true).easedInOut(),
            .rotateTo(x: 0, y: -0.05, z: 0.03, duration: 1.4, usesShortestUnitArc: true).easedInOut()
        ])
        body.runAction(.repeatForever(ponder), forKey: "mood")

        if hands.count == 2 {
            let chin = SCNAction.move(to: SCNVector3(0.62, -0.62, 0.78), duration: 0.4).easedOut()
            let tap = SCNAction.sequence([
                .moveBy(x: 0, y: 0.05, z: 0, duration: 0.18).easedInOut(),
                .moveBy(x: 0, y: -0.05, z: 0, duration: 0.18).easedInOut(),
                .wait(duration: 0.5)
            ])
            hands[1].runAction(.sequence([chin, .repeatForever(tap)]), forKey: "mood")
        }
    }

    private func celebrate() {
        startBlinking()
        pulseBulb(low: 0.9, high: 1.6, period: 0.6)
        squint(for: 1.4)
        mouth?.runAction(LumiActions.scale(from: SCNVector3(1, 1, 1), to: SCNVector3(1.15, 1.6, 1), duration: 0.2), forKey: "mood")

        guard !reduceMotion else { return }
        let jump = SCNAction.sequence([
            .moveBy(x: 0, y: 0.36, z: 0, duration: 0.2).easedOut(),
            .moveBy(x: 0, y: -0.36, z: 0, duration: 0.2).easedIn()
        ])
        root.runAction(.repeat(jump, count: 2), forKey: "hop")

        let squashed = SCNVector3(1.12 * restScale.x, 0.82 * restScale.y, 1.12 * restScale.z)
        let land = SCNAction.sequence([
            .wait(duration: 0.38),
            LumiActions.scale(from: restScale, to: squashed, duration: 0.07),
            LumiActions.scale(from: squashed, to: restScale, duration: 0.18),
            .wait(duration: 0.15),
            LumiActions.scale(from: restScale, to: squashed, duration: 0.07),
            LumiActions.scale(from: squashed, to: restScale, duration: 0.2),
            .run { [weak self] _ in DispatchQueue.main.async { self?.resumeIdleLater() } }
        ])
        body.runAction(land, forKey: "mood")

        for (index, hand) in hands.enumerated() {
            let side: Float = index == 0 ? -1 : 1
            let up = SCNAction.move(to: SCNVector3(side * 1.1, 0.3, 0.25), duration: 0.22).easedOut()
            let down = SCNAction.move(to: Self.handRest[index], duration: 0.4).easedInOut()
            hand.runAction(.sequence([up, .wait(duration: 0.6), down]), forKey: "mood")
        }
    }

    private func listen() {
        startBlinking()
        pulseBulb(low: 1.1, high: 1.4, period: 1.0)
        eyes.forEach { $0.runAction(LumiActions.scale(from: $0.scale, to: SCNVector3(1.05, 1.12, Self.eyeDepth), duration: 0.25), forKey: "pose") }
        guard !reduceMotion else { return }

        let nod = SCNAction.sequence([
            .rotateTo(x: 0.18, y: 0, z: 0.04, duration: 0.9, usesShortestUnitArc: true).easedInOut(),
            .rotateTo(x: 0.09, y: 0, z: -0.02, duration: 0.9, usesShortestUnitArc: true).easedInOut()
        ])
        body.runAction(.repeatForever(nod), forKey: "mood")
        if hands.count == 2 {
            hands[0].runAction(.move(to: SCNVector3(-0.98, 0.3, 0.42), duration: 0.35).easedOut(), forKey: "mood")
        }
    }

    private func talk() {
        startBlinking()
        pulseBulb(low: 0.8, high: 1.3, period: 0.35)
        if let mouth {
            let chatter = SCNAction.sequence([
                LumiActions.scale(from: SCNVector3(1, 1, 1), to: SCNVector3(1.05, 1.9, 1), duration: 0.11),
                LumiActions.scale(from: SCNVector3(1.05, 1.9, 1), to: SCNVector3(1, 1, 1), duration: 0.12),
                .wait(duration: 0.04, withRange: 0.08)
            ])
            mouth.runAction(.repeatForever(chatter), forKey: "mood")
        }
        guard !reduceMotion else { return }
        let bob = SCNAction.sequence([
            .rotateTo(x: 0.06, y: 0.05, z: 0.02, duration: 0.35, usesShortestUnitArc: true).easedInOut(),
            .rotateTo(x: -0.03, y: -0.05, z: -0.02, duration: 0.35, usesShortestUnitArc: true).easedInOut()
        ])
        body.runAction(.repeatForever(bob), forKey: "mood")
        if hands.count == 2 {
            let gesture = SCNAction.sequence([
                .move(to: SCNVector3(1.08, -0.05, 0.35), duration: 0.4).easedInOut(),
                .move(to: Self.handRest[1], duration: 0.45).easedInOut()
            ])
            hands[1].runAction(.repeatForever(gesture), forKey: "mood")
        }
    }

    // MARK: - Shared motion

    private func startFloating() {
        guard !reduceMotion else { return }
        let duration = 1.35
        let float = SCNAction.sequence([
            .moveBy(x: 0, y: 0.1, z: 0, duration: duration).easedInOut(),
            .moveBy(x: 0, y: -0.1, z: 0, duration: duration).easedInOut()
        ])
        root.runAction(.repeatForever(float), forKey: "float")
        let breathe = SCNAction.sequence([
            .scale(to: 0.86, duration: duration).easedInOut(),
            .scale(to: 1.0, duration: duration).easedInOut()
        ])
        shadow.runAction(.repeatForever(breathe), forKey: "float")
    }

    private func startBlinking() {
        guard !eyes.isEmpty else { return }
        for eye in eyes where eye.action(forKey: "blink") == nil {
            let blink = SCNAction.sequence([
                .wait(duration: 3.2, withRange: 2.4),
                LumiActions.scaleY(eye, from: 1, to: 0.1, duration: 0.07),
                LumiActions.scaleY(eye, from: 0.1, to: 1, duration: 0.1)
            ])
            eye.runAction(.repeatForever(blink), forKey: "blink")
        }
    }

    /// Happy "^ ^" eyes for a moment.
    private func squint(for seconds: Double) {
        for eye in eyes {
            eye.removeAction(forKey: "blink")
            eye.runAction(.sequence([
                LumiActions.scaleY(eye, from: 1, to: 0.42, duration: 0.1),
                .wait(duration: seconds),
                LumiActions.scaleY(eye, from: 0.42, to: 1, duration: 0.14),
                .run { [weak self] _ in DispatchQueue.main.async { self?.startBlinking() } }
            ]), forKey: "squint")
        }
    }

    private func pulseBulb(low: CGFloat, high: CGFloat, period: Double) {
        guard let bulbMaterial else { return }
        let node = SCNNode()
        node.name = "bulbDriver"
        scene.rootNode.childNode(withName: "bulbDriver", recursively: false)?.removeFromParentNode()
        scene.rootNode.addChildNode(node)
        node.runAction(.repeatForever(LumiActions.pulseEmission(bulbMaterial, low: low, high: high, period: reduceMotion ? 3 : period)))
    }

    /// After a one-off gesture (wave, jump), keep the mood but move like idle.
    private func resumeIdleLater() {
        guard mood == .wave || mood == .happy else { return }
        stopMoodActions()
        startIdle()
    }

    private func stopMoodActions() {
        [body, face].forEach { $0.removeAction(forKey: "mood") }
        hands.forEach { $0.removeAction(forKey: "mood") }
        mouth?.removeAction(forKey: "mood")
    }

    private func returnToRestPose() {
        let time = 0.3
        body.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: time, usesShortestUnitArc: true).easedOut(), forKey: "pose")
        face.runAction(.rotateTo(x: 0, y: 0, z: 0, duration: time, usesShortestUnitArc: true).easedOut(), forKey: "pose")
        for (index, hand) in hands.enumerated() {
            hand.runAction(.move(to: Self.handRest[index], duration: time).easedOut(), forKey: "pose")
        }
        if let mouth { mouth.runAction(LumiActions.scale(from: mouth.scale, to: SCNVector3(1, 1, 1), duration: 0.15), forKey: "pose") }
        eyes.forEach { $0.runAction(LumiActions.scale(from: $0.scale, to: SCNVector3(1, 1, Self.eyeDepth), duration: 0.15), forKey: "pose") }
    }

    // MARK: - Scene set-up

    private func setUpCamera() {
        let camera = SCNCamera()
        camera.fieldOfView = 26
        camera.zNear = 0.1
        camera.zFar = 50
        camera.wantsHDR = false
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0.12, 7.8)
        scene.rootNode.addChildNode(cameraNode)
    }

    private func setUpLights() {
        func light(_ type: SCNLight.LightType, color: UIColor, intensity: CGFloat, euler: SCNVector3 = SCNVector3Zero) -> SCNNode {
            let light = SCNLight()
            light.type = type
            light.color = color
            light.intensity = intensity
            let node = SCNNode()
            node.light = light
            node.eulerAngles = euler
            return node
        }
        scene.rootNode.addChildNode(light(.ambient, color: AppUIColor.shine, intensity: 320))
        scene.rootNode.addChildNode(light(.directional, color: AppUIColor.shine, intensity: 950, euler: SCNVector3(-0.7, 0.45, 0)))
        scene.rootNode.addChildNode(light(.directional, color: AppUIColor.shine, intensity: 280, euler: SCNVector3(-0.15, -0.95, 0)))
        scene.rootNode.addChildNode(light(.directional, color: AppUIColor.lumiGlow, intensity: 750, euler: SCNVector3(0.35, .pi, 0)))

        scene.lightingEnvironment.contents = LumiTextures.environment()
        scene.lightingEnvironment.intensity = 1.1
    }

    private func setUpShadow() {
        let plane = SCNPlane(width: 2.0, height: 2.0)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = LumiTextures.softShadow()
        material.writesToDepthBuffer = false
        material.blendMode = .alpha
        plane.materials = [material]
        shadow.geometry = plane
        shadow.eulerAngles.x = -.pi / 2
        shadow.position = SCNVector3(0, -1.34, 0)
        shadow.renderingOrder = -1
        scene.rootNode.addChildNode(shadow)
    }

    // MARK: - Designer model

    private func loadDesignerModel() -> Bool {
        guard let url = Bundle.main.url(forResource: "Nexa", withExtension: "usdz")
                ?? Bundle.main.url(forResource: "Lumi", withExtension: "usdz") else { return false }
        do {
            let imported = try SCNScene(url: url, options: [.checkConsistency: false])
            let container = SCNNode()
            imported.rootNode.childNodes.forEach { container.addChildNode($0) }

            let (center, radius) = container.boundingSphere
            let scale = 1.25 / max(radius, 0.001)
            container.scale = SCNVector3(scale, scale, scale)
            container.position = SCNVector3(-center.x * scale, -center.y * scale, -center.z * scale)
            body.addChildNode(container)

            container.enumerateHierarchy { node, _ in
                for key in node.animationKeys {
                    guard let player = node.animationPlayer(forKey: key) else { continue }
                    player.animation.repeatCount = .greatestFiniteMagnitude
                    player.play()
                }
            }
            usesDesignerModel = true
            AppLog.character.info("Using the designer's 3D model")
            return true
        } catch {
            AppLog.character.error("The 3D model could not be loaded: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: - Stand-in model

    private func buildStandIn() {
        restScale = SCNVector3(1, 0.95, 1)
        body.scale = restScale

        // Body: a soft, glossy orb with a faint inner glow.
        let orb = SCNSphere(radius: 1)
        orb.segmentCount = 96
        let skin = SCNMaterial()
        skin.lightingModel = .physicallyBased
        skin.diffuse.contents = AppUIColor.lumiBody
        skin.roughness.contents = 0.3
        skin.metalness.contents = 0.0
        skin.clearCoat.contents = 0.85
        skin.clearCoatRoughness.contents = 0.12
        skin.emission.contents = AppUIColor.lumiGlow
        skin.emission.intensity = 0.07
        orb.materials = [skin]
        bodyMaterial = skin
        body.addChildNode(SCNNode(geometry: orb))

        body.addChildNode(face)

        // Eyes with a highlight each.
        let eyeMaterial = SCNMaterial()
        eyeMaterial.lightingModel = .physicallyBased
        eyeMaterial.diffuse.contents = AppUIColor.lumiEye
        eyeMaterial.roughness.contents = 0.15
        let shineMaterial = SCNMaterial()
        shineMaterial.lightingModel = .constant
        shineMaterial.diffuse.contents = AppUIColor.shine

        for side: Float in [-1, 1] {
            let eye = SCNNode(geometry: SCNCapsule(capRadius: 0.088, height: 0.3))
            eye.geometry?.materials = [eyeMaterial]
            eye.position = SCNVector3(side * 0.31, 0.12, 0.925)
            eye.eulerAngles = SCNVector3(-0.12, side * 0.33, 0)
            eye.scale = SCNVector3(1, 1, Self.eyeDepth)
            let glint = SCNNode(geometry: SCNSphere(radius: 0.03))
            glint.geometry?.materials = [shineMaterial]
            glint.position = SCNVector3(0.028, 0.07, 0.085)
            eye.addChildNode(glint)
            face.addChildNode(eye)
            eyes.append(eye)
        }

        // Smile.
        let smile = CGMutablePath()
        smile.addArc(center: .zero, radius: 0.11, startAngle: .pi * 1.18, endAngle: .pi * 1.82, clockwise: false)
        let stroked = smile.copy(strokingWithWidth: 0.034, lineCap: .round, lineJoin: .round, miterLimit: 1)
        let mouthPath = UIBezierPath(cgPath: stroked)
        mouthPath.flatness = 0.002
        let mouthShape = SCNShape(path: mouthPath, extrusionDepth: 0.02)
        mouthShape.materials = [eyeMaterial]
        let mouth = SCNNode(geometry: mouthShape)
        mouth.position = SCNVector3(0, -0.07, 0.985)
        face.addChildNode(mouth)
        self.mouth = mouth

        // Cheeks.
        let cheekMaterial = SCNMaterial()
        cheekMaterial.lightingModel = .physicallyBased
        cheekMaterial.diffuse.contents = AppUIColor.lumiCheek
        cheekMaterial.emission.contents = AppUIColor.lumiCheek
        cheekMaterial.emission.intensity = 0.25
        cheekMaterial.roughness.contents = 0.6
        cheekMaterial.transparency = 0.7
        for side: Float in [-1, 1] {
            let cheek = SCNNode(geometry: SCNSphere(radius: 0.11))
            cheek.geometry?.materials = [cheekMaterial]
            cheek.position = SCNVector3(side * 0.56, -0.08, 0.81)
            cheek.eulerAngles = SCNVector3(0, side * 0.6, 0)
            cheek.scale = SCNVector3(1, 0.62, 0.35)
            face.addChildNode(cheek)
        }

        // Antenna with a glowing light.
        let antenna = SCNNode()
        antenna.position = SCNVector3(0, 0.9, 0)
        antenna.eulerAngles.z = -0.2
        let stem = SCNNode(geometry: SCNCylinder(radius: 0.026, height: 0.36))
        stem.geometry?.materials = [skin]
        stem.position = SCNVector3(0, 0.18, 0)
        antenna.addChildNode(stem)
        let bulbMaterial = SCNMaterial()
        bulbMaterial.lightingModel = .physicallyBased
        bulbMaterial.diffuse.contents = AppUIColor.lumiGlow
        bulbMaterial.emission.contents = AppUIColor.lumiGlow
        bulbMaterial.emission.intensity = 0.8
        bulbMaterial.roughness.contents = 0.2
        let bulb = SCNNode(geometry: SCNSphere(radius: 0.12))
        bulb.geometry?.materials = [bulbMaterial]
        bulb.position = SCNVector3(0, 0.4, 0)
        antenna.addChildNode(bulb)
        body.addChildNode(antenna)
        self.bulbMaterial = bulbMaterial

        // Floating hands.
        for rest in Self.handRest {
            let hand = SCNNode(geometry: SCNSphere(radius: 0.2))
            hand.geometry?.materials = [skin]
            hand.scale = SCNVector3(1, 0.86, 0.82)
            hand.position = rest
            body.addChildNode(hand)
            hands.append(hand)
        }
    }
}

// MARK: - Actions

nonisolated extension SCNAction {
    func easedIn() -> SCNAction { timingMode = .easeIn; return self }
    func easedOut() -> SCNAction { timingMode = .easeOut; return self }
    func easedInOut() -> SCNAction { timingMode = .easeInEaseOut; return self }
}

/// Custom SceneKit actions. Built outside the main actor because SceneKit runs
/// them on its render thread.
nonisolated enum LumiActions {

    static func scaleY(_ node: SCNNode, from: Float, to: Float, duration: TimeInterval) -> SCNAction {
        let action = SCNAction.customAction(duration: duration) { node, elapsed in
            let t = duration > 0 ? Float(elapsed / CGFloat(duration)) : 1
            let eased = t * t * (3 - 2 * t)
            node.scale.y = from + (to - from) * eased
        }
        return action
    }

    /// A non-uniform scale between two sizes, smoothstep-eased.
    static func scale(from start: SCNVector3, to target: SCNVector3, duration: TimeInterval) -> SCNAction {
        SCNAction.customAction(duration: duration) { node, elapsed in
            let t = duration > 0 ? Float(elapsed / CGFloat(duration)) : 1
            let eased = t * t * (3 - 2 * t)
            node.scale = SCNVector3(
                start.x + (target.x - start.x) * eased,
                start.y + (target.y - start.y) * eased,
                start.z + (target.z - start.z) * eased
            )
        }
    }

    static func pulseEmission(_ material: SCNMaterial, low: CGFloat, high: CGFloat, period: TimeInterval) -> SCNAction {
        SCNAction.customAction(duration: period) { _, elapsed in
            let phase = Double(elapsed) / period
            let wave = (1 - cos(phase * 2 * .pi)) / 2
            material.emission.intensity = low + (high - low) * CGFloat(wave)
        }
    }
}

// MARK: - Textures

/// Small images drawn in code from asset colors.
enum LumiTextures {

    /// A sky gradient used as the reflection environment.
    static func environment() -> UIImage {
        let size = CGSize(width: 64, height: 256)
        return UIGraphicsImageRenderer(size: size).image { context in
            let colors = [AppUIColor.heroTop.cgColor, AppUIColor.heroBottom.cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
        }
    }

    /// A soft round contact shadow.
    static func softShadow() -> UIImage {
        let size = CGSize(width: 128, height: 128)
        return UIGraphicsImageRenderer(size: size).image { context in
            let colors = [
                AppUIColor.shadow.withAlphaComponent(0.32).cgColor,
                AppUIColor.shadow.withAlphaComponent(0).cgColor
            ] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else { return }
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            context.cgContext.drawRadialGradient(
                gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: size.width / 2, options: []
            )
        }
    }
}
