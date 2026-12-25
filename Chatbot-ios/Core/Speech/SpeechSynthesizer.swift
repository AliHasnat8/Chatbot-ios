//
//  SpeechSynthesizer.swift
//  Lumi
//
//  Reads Lumi's answers aloud with the system voices (on the device; nothing
//  is sent anywhere). Markdown is stripped first so symbols are not spoken.
//

import AVFoundation
import Foundation
import Localize_Swift
import NaturalLanguage
import Observation

@Observable
final class SpeechSynthesizer {

    /// The message being read, if any.
    private(set) var speakingID: UUID?
    private(set) var isSpeaking = false
    /// Bumped each time an utterance finishes on its own (not when stopped).
    private(set) var finishedCount = 0

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private let proxy = SpeechDelegateProxy()
    @ObservationIgnored private let settings: AppSettings

    init(settings: AppSettings = .shared) {
        self.settings = settings
        synthesizer.delegate = proxy
        proxy.onFinish = { [weak self] stopped in
            Task { @MainActor [weak self] in self?.utteranceEnded(stopped: stopped) }
        }
    }

    /// Reads `text`. Tapping the same message again stops it.
    func speak(_ text: String, id: UUID? = nil) {
        if isSpeaking {
            let same = id != nil && id == speakingID
            stop()
            if same { return }
        }
        let spoken = Self.plainText(fromMarkdown: text)
        guard !spoken.isEmpty else { return }

        prepareAudioSession()
        let utterance = AVSpeechUtterance(string: spoken)
        utterance.voice = voice(for: spoken)
        utterance.rate = Self.rate(for: settings.speechRate)
        utterance.pitchMultiplier = 1.05
        utterance.postUtteranceDelay = 0.05
        speakingID = id
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    func stop() {
        guard synthesizer.isSpeaking || isSpeaking else { return }
        synthesizer.stopSpeaking(at: .immediate)
        speakingID = nil
        isSpeaking = false
    }

    // MARK: - Voices

    /// The user's voice, else the best installed voice for the app language.
    var voice: AVSpeechSynthesisVoice? {
        if let id = settings.voiceIdentifier, let chosen = AVSpeechSynthesisVoice(identifier: id) {
            return chosen
        }
        return Self.voices(for: Localize.currentLanguage()).first
            ?? AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
    }

    /// The voice for this text: the usual one, unless the text is in another language
    /// (an answer in French while the app is in English), then the best voice for that language.
    private func voice(for text: String) -> AVSpeechSynthesisVoice? {
        let usual = voice
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(String(text.prefix(400)))
        guard let language = recognizer.dominantLanguage?.rawValue,
              let confidence = recognizer.languageHypotheses(withMaximum: 1)[NLLanguage(language)], confidence > 0.6
        else { return usual }
        if let usual, usual.language.hasPrefix(String(language.prefix(2))) { return usual }
        return Self.voices(for: language).first ?? usual
    }

    /// Installed voices for a language, best quality first.
    static func voices(for languageCode: String) -> [AVSpeechSynthesisVoice] {
        let prefix = String(languageCode.prefix(2))
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix(prefix) }
            .sorted { lhs, rhs in
                if lhs.quality != rhs.quality { return lhs.quality.rawValue > rhs.quality.rawValue }
                return lhs.name < rhs.name
            }
    }

    // MARK: - Private

    private func utteranceEnded(stopped: Bool) {
        speakingID = nil
        isSpeaking = false
        if !stopped { finishedCount += 1 }
    }

    private func prepareAudioSession() {
        let session = AVAudioSession.sharedInstance()
        // Keep whatever category voice mode set (play and record); otherwise play speech.
        if session.category != .playAndRecord {
            try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        }
        try? session.setActive(true, options: [])
    }

    /// Maps the 0…1 setting onto the comfortable part of AVSpeech's range.
    private static func rate(for setting: Double) -> Float {
        let minimum = Double(AVSpeechUtteranceMinimumSpeechRate)
        let maximum = Double(AVSpeechUtteranceMaximumSpeechRate)
        let low = minimum + (maximum - minimum) * 0.38
        let high = minimum + (maximum - minimum) * 0.62
        return Float(low + (high - low) * setting)
    }

    /// Removes Markdown symbols so they are not read out.
    static func plainText(fromMarkdown markdown: String) -> String {
        var lines: [String] = []
        var inCode = false
        for raw in markdown.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") { inCode.toggle(); continue }
            if inCode { continue }
            var cleaned = line
            while cleaned.hasPrefix("#") || cleaned.hasPrefix(">") { cleaned.removeFirst() }
            if cleaned.hasPrefix("- ") || cleaned.hasPrefix("* ") || cleaned.hasPrefix("+ ") { cleaned.removeFirst(2) }
            cleaned = cleaned
                .replacingOccurrences(of: "**", with: "")
                .replacingOccurrences(of: "__", with: "")
                .replacingOccurrences(of: "`", with: "")
                .replacingOccurrences(of: "|", with: " ")
                .replacingOccurrences(of: "*", with: "")
            if cleaned.allSatisfy({ $0 == "-" || $0 == " " || $0 == ":" }) { continue }
            lines.append(cleaned.trimmingCharacters(in: .whitespaces))
        }
        return lines.filter { !$0.isEmpty }.joined(separator: "\n")
    }
}

/// Receives the synthesizer's callbacks (which may come on any thread) and
/// hands them to the main actor.
nonisolated private final class SpeechDelegateProxy: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {

    var onFinish: (@Sendable (_ stopped: Bool) -> Void)?

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        onFinish?(false)
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        onFinish?(true)
    }
}
