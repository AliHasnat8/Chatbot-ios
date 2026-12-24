//
//  SpeechRecognizer.swift
//  Lumi
//
//  Turns the user's voice into text, for dictation in the composer and for
//  voice mode. Uses on-device recognition when the device supports it.
//

import AVFoundation
import Foundation
import Localize_Swift
import Observation
import Speech
import OSLog

@Observable
final class SpeechRecognizer {

    enum Failure: Error, Equatable {
        case notAuthorized
        case unavailable
        case audio
    }

    /// The words heard so far in this session.
    private(set) var transcript = ""
    private(set) var isRecording = false
    /// Microphone loudness, 0…1, smoothed for animation.
    private(set) var level: Double = 0
    /// When the transcript last changed, for silence detection.
    private(set) var lastSpeechAt: Date?

    @ObservationIgnored private var recognizer: SFSpeechRecognizer?
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?
    @ObservationIgnored private let capture = AudioCapture()

    // MARK: - Permission

    /// Asks for speech recognition and microphone access if needed.
    func requestAuthorization() async -> Bool {
        let speech: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in continuation.resume(returning: status) }
        }
        guard speech == .authorized else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    static var isDenied: Bool {
        SFSpeechRecognizer.authorizationStatus() == .denied
            || SFSpeechRecognizer.authorizationStatus() == .restricted
            || AVAudioApplication.shared.recordPermission == .denied
    }

    // MARK: - Recording

    func start() async throws {
        if isRecording { stop() }
        guard await requestAuthorization() else { throw Failure.notAuthorized }

        let locale = Locale(identifier: Localize.currentLanguage())
        let recognizer = SFSpeechRecognizer(locale: locale) ?? SFSpeechRecognizer()
        guard let recognizer, recognizer.isAvailable else { throw Failure.unavailable }
        self.recognizer = recognizer

        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            throw Failure.audio
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        if recognizer.supportsOnDeviceRecognition { request.requiresOnDeviceRecognition = true }
        self.request = request

        transcript = ""
        lastSpeechAt = nil
        task = Self.makeTask(recognizer: recognizer, request: request) { [weak self] text, isFinal, failed in
            Task { @MainActor [weak self] in self?.handle(text: text, isFinal: isFinal, failed: failed) }
        }

        do {
            try capture.start(feeding: request) { [weak self] power in
                Task { @MainActor [weak self] in self?.updateLevel(power) }
            }
        } catch {
            stop()
            throw Failure.audio
        }
        isRecording = true
        AppLog.speech.info("Listening started")
    }

    /// Stops listening and returns what was heard.
    @discardableResult
    func stop() -> String {
        capture.stop()
        request?.endAudio()
        task?.finish()
        task = nil
        request = nil
        isRecording = false
        level = 0
        return transcript
    }

    /// Stops and forgets the transcript.
    func cancel() {
        task?.cancel()
        stop()
        transcript = ""
    }

    // MARK: - Callbacks

    private func handle(text: String?, isFinal: Bool, failed: Bool) {
        if let text, !text.isEmpty, text != transcript {
            transcript = text
            lastSpeechAt = .now
        }
        if isFinal || failed, isRecording {
            stop()
        }
    }

    private func updateLevel(_ power: Float) {
        // dB (about −60 … 0) to 0…1, then smooth.
        let normalized = max(0, min(1, (Double(power) + 55) / 55))
        level = level * 0.6 + normalized * 0.4
    }

    /// Built outside the main actor so the handler is not main-actor isolated.
    nonisolated private static func makeTask(
        recognizer: SFSpeechRecognizer,
        request: SFSpeechAudioBufferRecognitionRequest,
        onUpdate: @escaping @Sendable (String?, Bool, Bool) -> Void
    ) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            onUpdate(result?.bestTranscription.formattedString, result?.isFinal ?? false, error != nil)
        }
    }
}

/// Feeds microphone audio to the recognizer on the audio thread.
nonisolated private final class AudioCapture: @unchecked Sendable {

    private let engine = AVAudioEngine()

    func start(feeding request: SFSpeechAudioBufferRecognitionRequest, onPower: @escaping @Sendable (Float) -> Void) throws {
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
            onPower(Self.power(of: buffer))
        }
        engine.prepare()
        try engine.start()
    }

    func stop() {
        guard engine.isRunning else { return }
        engine.stop()
        engine.inputNode.removeTap(onBus: 0)
    }

    /// Average power of a buffer in decibels.
    private static func power(of buffer: AVAudioPCMBuffer) -> Float {
        guard let channel = buffer.floatChannelData?[0] else { return -60 }
        let count = Int(buffer.frameLength)
        guard count > 0 else { return -60 }
        var sum: Float = 0
        for index in 0..<count { sum += channel[index] * channel[index] }
        let rms = (sum / Float(count)).squareRoot()
        return 20 * log10(max(rms, 0.000_01))
    }
}
