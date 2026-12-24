//
//  VoiceModeView.swift
//  Lumi
//
//  Talk to Lumi. A living orb sits in the middle: it swirls gently while idle,
//  swells with the user's voice while listening, spins while thinking and
//  pulses while Lumi speaks. Speech is recognised on the device, sent when the
//  user pauses, and the answer is read aloud; then it listens again.
//  Everything said is saved in the current chat.
//

import AVFoundation
import Localize_Swift
import SwiftUI

struct VoiceModeView: View {

    enum Phase: Equatable {
        case idle
        case listening
        case thinking
        case speaking
    }

    @Environment(AppRouter.self) private var router
    @Environment(ChatController.self) private var chat
    @Environment(AIService.self) private var ai
    @Environment(SpeechRecognizer.self) private var recognizer
    @Environment(SpeechSynthesizer.self) private var speech
    @Environment(AppSettings.self) private var settings
    @Environment(\.haptics) private var haptics

    @State private var phase: Phase = .idle
    @State private var heard = ""
    @State private var answer = ""
    @State private var problem: String?
    @State private var silenceTask: Task<Void, Never>?
    @State private var isMuted = false

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar

                Spacer(minLength: 0)

                ZStack {
                    VoiceOrb(phase: phase, level: recognizer.level)
                        .frame(width: Responsive.size(260), height: Responsive.size(260))
                    LumiCharacterView(mood: lumiMood, onPoke: { haptics.play(.poke) })
                        .frame(width: Responsive.size(170), height: Responsive.size(170))
                        .offset(y: Responsive.size(8))
                }
                    .onTapGesture(perform: mainAction)
                    .entrance(.pop(from: 0.3))
                    .accessibilityLabel(statusKey.localized())
                    .accessibilityAddTraits(.isButton)

                Spacer(minLength: 0)

                VStack(spacing: AppSpacing.sm) {
                    Text(statusKey.localized())
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                        .contentTransition(.opacity)
                        .animation(AppAnimation.standard, value: phase)

                    ScrollView {
                        Text(caption)
                            .font(AppFont.body)
                            .foregroundStyle(AppColor.textSecondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .animation(AppAnimation.standard, value: caption)
                    }
                    .frame(height: Responsive.size(96))
                    .scrollIndicators(.hidden)

                    if let problem {
                        Text(problem)
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.danger)
                            .multilineTextAlignment(.center)
                            .transition(.opacity)
                    }
                    if ai.isOutOfMessages {
                        Button(action: openPaywall) {
                            Label("chat.limit.action".localized(), systemImage: "sparkles")
                                .font(AppFont.subheadlineMedium)
                                .foregroundStyle(AppColor.textOnPremium)
                                .padding(.horizontal, AppSpacing.lg)
                                .padding(.vertical, AppSpacing.xs)
                                .background(AppColor.premiumGradient, in: Capsule())
                                .shimmer()
                        }
                        .buttonStyle(PressableStyle(pressedScale: 0.94))
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, AppSpacing.xl)

                controls
                    .padding(.top, AppSpacing.md)
                    .padding(.bottom, AppSpacing.lg)
            }
        }
        .onAppear {
            chat.isVoiceModeActive = true
            #if DEBUG
            // LUMI_VOICE_PREVIEW=1 shows the screen without asking for the microphone.
            if ProcessInfo.processInfo.environment["LUMI_VOICE_PREVIEW"] != nil { return }
            #endif
            startListening()
        }
        .onDisappear {
            chat.isVoiceModeActive = false
            silenceTask?.cancel()
            recognizer.cancel()
            speech.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        .onChange(of: recognizer.transcript) { _, text in
            guard phase == .listening else { return }
            heard = text
            scheduleSilenceCheck()
        }
        .onChange(of: recognizer.isRecording) { _, isRecording in
            if !isRecording, phase == .listening { finishListening() }
        }
        .onChange(of: speech.finishedCount) { _, _ in
            guard phase == .speaking else { return }
            phase = .idle
            if settings.voiceAutoListen, !isMuted { startListening() }
        }
    }

    // MARK: - Pieces

    private var topBar: some View {
        HStack {
            HStack(spacing: AppSpacing.xs) {
                LumiAvatar(size: Responsive.size(32))
                Text(settings.assistantName)
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textPrimary)
            }
            Spacer()
            Button {
                settings.voiceAutoListen.toggle()
                haptics.play(settings.voiceAutoListen ? .toggleOn : .toggleOff)
            } label: {
                Label(
                    (settings.voiceAutoListen ? "voice.hands_free_on" : "voice.hands_free_off").localized(),
                    systemImage: settings.voiceAutoListen ? "infinity" : "hand.tap"
                )
                .font(AppFont.footnoteMedium)
                .foregroundStyle(AppColor.textSecondary)
                .padding(.horizontal, AppSpacing.sm)
                .padding(.vertical, 7)
                .background(AppColor.surfaceRaised, in: Capsule())
                .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle(pressedScale: 0.92))
            .accessibilityLabel("voice.auto_listen".localized())
        }
        .padding(.horizontal, AppSpacing.lg)
        .padding(.top, AppSpacing.sm)
    }

    private var controls: some View {
        HStack {
            CircleIconButton(
                systemName: isMuted ? "mic.slash.fill" : "mic.fill",
                size: Responsive.size(64),
                accessibilityKey: isMuted ? "voice.unmute" : "voice.mute"
            ) {
                toggleMute()
            }
            .overlay {
                if isMuted {
                    Circle().strokeBorder(AppColor.danger.opacity(0.6), lineWidth: 2)
                        .transition(.opacity)
                }
            }

            Spacer()

            if phase == .speaking {
                CircleIconButton(systemName: "stop.fill", size: Responsive.size(64), accessibilityKey: "voice.stop_speaking") {
                    speech.stop()
                    phase = .idle
                    if !isMuted { startListening() }
                }
                .transition(.scale(scale: 0.5).combined(with: .opacity))
                Spacer()
            }

            CircleIconButton(systemName: "xmark", size: Responsive.size(64), accessibilityKey: "common.close") {
                router.dismissFullScreen()
            }
        }
        .padding(.horizontal, AppSpacing.xxl)
        .animation(AppAnimation.bouncy, value: phase)
        .animation(AppAnimation.snappy, value: isMuted)
    }

    /// Lumi acts out what is happening.
    private var lumiMood: LumiMood {
        switch phase {
        case .idle: .idle
        case .listening: .listening
        case .thinking: .thinking
        case .speaking: .talking
        }
    }

    private var statusKey: String {
        if isMuted && phase == .idle { return "voice.status.muted" }
        switch phase {
        case .idle: return "voice.status.idle"
        case .listening: return "voice.status.listening"
        case .thinking: return "voice.status.thinking"
        case .speaking: return "voice.status.speaking"
        }
    }

    private var caption: String {
        switch phase {
        case .idle: answer.isEmpty ? "voice.hint".localized() : SpeechSynthesizer.plainText(fromMarkdown: answer)
        case .listening: heard.isEmpty ? "voice.say_something".localized() : heard
        case .thinking: heard
        case .speaking: SpeechSynthesizer.plainText(fromMarkdown: answer)
        }
    }

    // MARK: - Flow

    private func mainAction() {
        switch phase {
        case .idle:
            if isMuted { isMuted = false }
            startListening()
        case .listening:
            finishListening()
        case .speaking:
            speech.stop()
            startListening()
        case .thinking:
            break
        }
    }

    private func toggleMute() {
        isMuted.toggle()
        haptics.play(isMuted ? .toggleOff : .toggleOn)
        if isMuted {
            silenceTask?.cancel()
            recognizer.cancel()
            if phase == .listening { phase = .idle }
        } else if phase == .idle {
            startListening()
        }
    }

    private func startListening() {
        guard !isMuted else { return }
        guard !ai.isOutOfMessages else {
            // Nothing could be answered: say so (with Upgrade) before the user starts talking.
            phase = .idle
            problem = (ai.hasDailyAllowance ? "error.daily_free_limit" : "error.free_limit").localized()
            return
        }
        problem = nil
        heard = ""
        speech.stop()
        Task {
            do {
                try await recognizer.start()
                phase = .listening
                haptics.play(.toggleOn)
                scheduleSilenceCheck(timeout: 8)
            } catch SpeechRecognizer.Failure.notAuthorized {
                phase = .idle
                problem = "speech.error.permission".localized()
            } catch {
                phase = .idle
                problem = "speech.error.unavailable".localized()
            }
        }
    }

    /// Sends after a pause in speech (or gives up after a long silence).
    private func scheduleSilenceCheck(timeout: Double = 1.6) {
        silenceTask?.cancel()
        silenceTask = Task {
            try? await Task.sleep(for: .seconds(timeout))
            guard !Task.isCancelled, phase == .listening else { return }
            finishListening()
        }
    }

    /// Closes voice mode, then opens the paywall (one cover at a time).
    private func openPaywall() {
        let router = router
        router.dismissFullScreen()
        Task {
            try? await Task.sleep(for: .seconds(0.45))
            router.present(.paywall)
        }
    }

    private func finishListening() {
        silenceTask?.cancel()
        let text = recognizer.stop().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            phase = .idle
            return
        }
        heard = text
        phase = .thinking
        haptics.play(.messageSent)
        Task {
            if let reply = await chat.send(text) {
                answer = reply
                phase = .speaking
                speech.speak(reply)
            } else {
                phase = .idle
                problem = chat.activeConversation?.messages.last?.errorText ?? "error.generic".localized()
            }
        }
    }
}

// MARK: - Orb

/// A glossy sphere of drifting blue clouds. Listening makes it swell with the
/// voice, thinking makes it spin, speaking makes it pulse.
struct VoiceOrb: View {

    let phase: VoiceModeView.Phase
    let level: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)
            GeometryReader { proxy in
                let size = min(proxy.size.width, proxy.size.height)
                ZStack {
                    Circle()
                        .fill(RadialGradient(
                            colors: [AppColor.orbLight, AppColor.orbMid, AppColor.orbDeep],
                            center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: size * 0.75
                        ))

                    ForEach(0..<4, id: \.self) { index in
                        let speed = spin * (0.35 + Double(index) * 0.12) * (index.isMultiple(of: 2) ? 1 : -1)
                        let angle = time * speed + Double(index) * 1.6
                        Ellipse()
                            .fill(LinearGradient(
                                colors: [index.isMultiple(of: 2) ? AppColor.orbDeep : AppColor.orbLight, AppColor.orbMid.opacity(0)],
                                startPoint: .top, endPoint: .bottom
                            ))
                            .frame(width: size * 0.95, height: size * 0.55)
                            .offset(x: size * 0.16 * cos(angle * 0.7), y: size * 0.16 * sin(angle * 0.9))
                            .rotationEffect(.radians(angle))
                            .blur(radius: size * 0.08)
                            .opacity(0.75)
                    }

                    Circle()
                        .fill(RadialGradient(colors: [AppColor.shine.opacity(0.85), AppColor.shine.opacity(0)], center: .center, startRadius: 0, endRadius: size * 0.28))
                        .frame(width: size * 0.55, height: size * 0.55)
                        .offset(x: -size * 0.14, y: -size * 0.18)
                        .blur(radius: size * 0.03)
                }
                .frame(width: size, height: size)
                .clipShape(Circle())
                .drawingGroup()
                .scaleEffect(scale(time: time))
                .shadow(color: AppColor.orbMid.opacity(0.45), radius: size * 0.12)
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
        }
        .animation(AppAnimation.bouncy, value: phase)
    }

    /// How fast the clouds turn.
    private var spin: Double {
        switch phase {
        case .idle: 0.6
        case .listening: 1.0
        case .thinking: 2.6
        case .speaking: 1.3
        }
    }

    private func scale(time: Double) -> CGFloat {
        guard !reduceMotion else { return 1 }
        switch phase {
        case .idle:
            return CGFloat(1 + 0.025 * sin(time * 1.6))
        case .listening:
            return CGFloat(0.94 + min(level, 1) * 0.22)
        case .thinking:
            return CGFloat(0.9 + 0.02 * sin(time * 3))
        case .speaking:
            return CGFloat(1 + 0.06 * abs(sin(time * 4.2)) + 0.03 * sin(time * 7.1))
        }
    }
}
