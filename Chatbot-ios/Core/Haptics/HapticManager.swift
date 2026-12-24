//
//  HapticManager.swift
//  Lumi
//
//  Plays `HapticFeedback` values, and owns every piece of state needed to do
//  that well: generator caching, Core Haptics engine lifecycle, hardware
//  capability checks, Low Power Mode, and the user's own on/off preference.
//
//  Views never touch `UIFeedbackGenerator` or `CHHapticEngine` directly — they
//  call `HapticManager.shared.play(.buttonRelease)` or, more usually, get it for
//  free from `AppButton` and the `.hapticFeedback(...)` modifier.
//

import CoreHaptics
import Observation
import OSLog
import SwiftUI
import UIKit

@Observable
final class HapticManager {

    static let shared = HapticManager()

    // MARK: - User preference

    private enum StorageKey {
        static let isEnabled = "settings.haptics.enabled"
    }

    /// User-facing switch, surfaced in Settings. Persisted across launches.
    var isEnabled: Bool {
        didSet {
            guard oldValue != isEnabled else { return }
            defaults.set(isEnabled, forKey: StorageKey.isEnabled)
            if isEnabled {
                prepare()
            } else {
                teardownEngine()
            }
        }
    }

    // MARK: - Capability

    /// Whether this device has a Taptic Engine at all. iPads and the Simulator
    /// report `false`, in which case every call becomes a cheap no-op.
    @ObservationIgnored
    private(set) lazy var supportsHaptics: Bool = CHHapticEngine
        .capabilitiesForHardware()
        .supportsHaptics

    /// Core Haptics is unavailable in Low Power Mode; UIKit generators still are.
    private var isLowPowerModeEnabled: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    /// The gate every playback path checks first.
    private var canPlay: Bool { isEnabled && supportsHaptics }

    // MARK: - Dependencies & cached state

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var engine: CHHapticEngine?
    @ObservationIgnored private var isEngineRunning = false

    @ObservationIgnored
    private var impactGenerators: [UIImpactFeedbackGenerator.FeedbackStyle: UIImpactFeedbackGenerator] = [:]
    @ObservationIgnored private lazy var selectionGenerator = UISelectionFeedbackGenerator()
    @ObservationIgnored private lazy var notificationGenerator = UINotificationFeedbackGenerator()

    // MARK: - Init

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Haptics default to on — absence of the key means "never configured".
        self.isEnabled = defaults.object(forKey: StorageKey.isEnabled) as? Bool ?? true
    }

    // MARK: - Warm-up

    /// Pre-arms the Taptic Engine so the *first* haptic of the session is not
    /// noticeably late. Called during app bootstrap from the splash screen.
    func prepare() {
        guard canPlay else { return }

        selectionGenerator.prepare()
        notificationGenerator.prepare()
        impactGenerator(for: .light).prepare()
        impactGenerator(for: .medium).prepare()

        startEngineIfNeeded()
    }

    // MARK: - Playback

    /// Plays a semantic feedback value. Safe to call from anywhere, on any
    /// device — unsupported hardware and a disabled preference both no-op.
    func play(_ feedback: HapticFeedback) {
        guard canPlay else { return }

        switch feedback.recipe {
        case let .impact(style, intensity):
            let generator = impactGenerator(for: style)
            generator.impactOccurred(intensity: intensity)
            // Re-arm for the next tap; generators go cold after firing.
            generator.prepare()

        case .selection:
            selectionGenerator.selectionChanged()
            selectionGenerator.prepare()

        case let .notification(type):
            notificationGenerator.notificationOccurred(type)
            notificationGenerator.prepare()

        case let .pattern(events):
            playPattern(events, fallback: feedback)
        }
    }

    /// Plays `feedback` only when `condition` holds — keeps `if` statements out
    /// of view bodies.
    func play(_ feedback: HapticFeedback, when condition: Bool) {
        guard condition else { return }
        play(feedback)
    }

    // MARK: - Core Haptics

    private func playPattern(_ events: [HapticPatternEvent], fallback feedback: HapticFeedback) {
        // Low Power Mode silences Core Haptics entirely, so approximate the
        // pattern with a UIKit impact rather than giving the user nothing.
        guard !isLowPowerModeEnabled else {
            playApproximation(of: events)
            return
        }

        startEngineIfNeeded()

        guard let engine, isEngineRunning else {
            playApproximation(of: events)
            return
        }

        do {
            let pattern = try CHHapticPattern(events: events.map(makeEvent), parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // A failed pattern must never cost the user their feedback.
            logHapticFailure(error, context: "playing \(feedback)")
            playApproximation(of: events)
        }
    }

    private func makeEvent(from event: HapticPatternEvent) -> CHHapticEvent {
        let parameters = [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: event.intensity),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: event.sharpness)
        ]

        if let duration = event.duration {
            return CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: parameters,
                relativeTime: event.relativeTime,
                duration: duration
            )
        }

        return CHHapticEvent(
            eventType: .hapticTransient,
            parameters: parameters,
            relativeTime: event.relativeTime
        )
    }

    /// Collapses a multi-event pattern into the closest single UIKit impact,
    /// used whenever the engine is unavailable.
    private func playApproximation(of events: [HapticPatternEvent]) {
        let peak = events.map(\.intensity).max() ?? 0.6
        let style: UIImpactFeedbackGenerator.FeedbackStyle = switch peak {
        case ..<0.5: .soft
        case ..<0.8: .medium
        default: .heavy
        }
        let generator = impactGenerator(for: style)
        generator.impactOccurred(intensity: CGFloat(peak))
        generator.prepare()
    }

    // MARK: - Engine lifecycle

    private func startEngineIfNeeded() {
        guard canPlay, !isLowPowerModeEnabled, !isEngineRunning else { return }

        do {
            let engine = try self.engine ?? CHHapticEngine()
            self.engine = engine

            // The system stops the engine when the app backgrounds or another
            // process takes the Taptic Engine; flag it so the next play restarts.
            engine.stoppedHandler = { [weak self] _ in
                Task { @MainActor in self?.isEngineRunning = false }
            }

            // After a server restart the engine must be started again and all
            // previously created players are invalid.
            engine.resetHandler = { [weak self] in
                Task { @MainActor in
                    self?.isEngineRunning = false
                    self?.startEngineIfNeeded()
                }
            }

            // Let the engine idle-stop quickly; `play` restarts it on demand.
            engine.isAutoShutdownEnabled = true
            engine.playsHapticsOnly = true

            try engine.start()
            isEngineRunning = true
        } catch {
            logHapticFailure(error, context: "starting engine")
            engine = nil
            isEngineRunning = false
        }
    }

    private func teardownEngine() {
        engine?.stop()
        engine = nil
        isEngineRunning = false
    }

    // MARK: - Helpers

    private func impactGenerator(
        for style: UIImpactFeedbackGenerator.FeedbackStyle
    ) -> UIImpactFeedbackGenerator {
        if let cached = impactGenerators[style] { return cached }
        let generator = UIImpactFeedbackGenerator(style: style)
        impactGenerators[style] = generator
        return generator
    }

    private func logHapticFailure(_ error: any Error, context: String) {
        AppLog.haptics.error(
            "Failed while \(context, privacy: .public): \(error.localizedDescription, privacy: .public)"
        )
    }
}

// MARK: - SwiftUI integration

extension EnvironmentValues {
    /// Lets views reach haptics through the environment, which keeps previews
    /// and tests able to inject a silent instance.
    @Entry var haptics: HapticManager = .shared
}

extension View {

    /// Fires a haptic whenever `trigger` changes.
    ///
    /// Preferred over calling `play` inside `onChange` by hand because it keeps
    /// the intent declarative and adjacent to the view it belongs to.
    func hapticFeedback<T: Equatable>(
        _ feedback: HapticFeedback,
        trigger: T
    ) -> some View {
        modifier(HapticTriggerModifier(feedback: feedback, trigger: trigger, condition: { _, _ in true }))
    }

    /// Fires a haptic on change, but only when `condition` approves the
    /// old → new transition. Useful for "only buzz when it becomes true".
    func hapticFeedback<T: Equatable>(
        _ feedback: HapticFeedback,
        trigger: T,
        condition: @escaping (T, T) -> Bool
    ) -> some View {
        modifier(HapticTriggerModifier(feedback: feedback, trigger: trigger, condition: condition))
    }
}

private struct HapticTriggerModifier<T: Equatable>: ViewModifier {
    @Environment(\.haptics) private var haptics

    let feedback: HapticFeedback
    let trigger: T
    let condition: (T, T) -> Bool

    func body(content: Content) -> some View {
        content.onChange(of: trigger) { oldValue, newValue in
            guard condition(oldValue, newValue) else { return }
            haptics.play(feedback)
        }
    }
}
