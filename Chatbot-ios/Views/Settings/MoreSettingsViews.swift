//
//  MoreSettingsViews.swift
//  Lumi
//
//  Settings sub-screens: language, Lumi's name, and voice.
//

import AVFoundation
import Localize_Swift
import SwiftUI

// MARK: - Language

struct LanguageSelectionView: View {

    @Environment(\.localization) private var localization
    @Environment(\.haptics) private var haptics

    var body: some View {
        VStack(spacing: 0) {
            PushedScreenHeader(titleKey: "settings.language")
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(localization.availableLanguages.enumerated()), id: \.element) { index, language in
                        Button {
                            haptics.play(.selection)
                            localization.setLanguage(language)
                        } label: {
                            HStack(spacing: AppSpacing.sm) {
                                Text(language.flag).font(.system(size: Responsive.size(26)))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(language.endonym)
                                        .font(AppFont.bodyMedium)
                                        .foregroundStyle(AppColor.textPrimary)
                                    Text(language.englishName)
                                        .font(AppFont.footnote)
                                        .foregroundStyle(AppColor.textSecondary)
                                }
                                Spacer()
                                if language == localization.language {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(AppFont.title2)
                                        .foregroundStyle(AppColor.brand)
                                        .transition(.appPop)
                                }
                            }
                            .padding(AppSpacing.md)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle(pressedScale: 0.98, pressHaptic: nil))
                        .entrance(.slideUp(distance: 14), index: index, step: 0.03)
                        if index < localization.availableLanguages.count - 1 {
                            SettingsDivider()
                        }
                    }
                }
                .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
                .appShadow(.subtle)
                .padding(AppSpacing.md)

                Text("language.more_soon".localized())
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, AppSpacing.xl)
                    .responsiveContentWidth(.reading)
            }
        }
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
    }
}

// MARK: - Personalize

struct PersonalizeView: View {

    @Environment(AppSettings.self) private var settings
    @Environment(\.haptics) private var haptics

    @State private var name = ""
    @State private var mood: LumiMood = .wave
    @FocusState private var focused: Bool

    private let maxLength = 20

    var body: some View {
        VStack(spacing: 0) {
            PushedScreenHeader(titleKey: "settings.personalize")
            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    VStack(spacing: -Responsive.size(14)) {
                        LumiStage(mood: mood, onPoke: { haptics.play(.poke) })
                            .frame(width: Responsive.size(200), height: Responsive.size(200))
                        Text(previewName)
                            .font(AppFont.title2)
                            .foregroundStyle(AppColor.textPrimary)
                            .padding(.horizontal, AppSpacing.lg)
                            .padding(.vertical, AppSpacing.xs)
                            .background(AppColor.surface, in: Capsule())
                            .appShadow(.card)
                            .contentTransition(.interpolate)
                            .animation(AppAnimation.snappy, value: previewName)
                    }
                    .entrance(.pop(from: 0.7))

                    VStack(alignment: .leading, spacing: AppSpacing.xs) {
                        SectionLabel(key: "personalize.name")
                        HStack {
                            TextField("", text: $name, prompt: Text("lumi.name".localized()).foregroundStyle(AppColor.textTertiary))
                                .font(AppFont.body)
                                .foregroundStyle(AppColor.textPrimary)
                                .focused($focused)
                                .submitLabel(.done)
                                .onChange(of: name) { _, value in
                                    if value.count > maxLength { name = String(value.prefix(maxLength)) }
                                    settings.customAssistantName = name
                                }
                            Text("\(name.count)/\(maxLength)")
                                .font(AppFont.caption)
                                .foregroundStyle(AppColor.textTertiary)
                                .monospacedDigit()
                        }
                        .padding(AppSpacing.md)
                        .cardStyle(radius: AppRadius.md, shadow: .subtle)
                        Text("personalize.note".localized())
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.textSecondary)
                            .padding(.horizontal, AppSpacing.xs)
                    }

                    if !name.isEmpty {
                        SecondaryButton(title: String(format: "personalize.reset".localized(), "lumi.name".localized()), systemImage: "arrow.uturn.backward") {
                            haptics.play(.light)
                            withAnimation(AppAnimation.snappy) { name = "" }
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                }
                .padding(AppSpacing.md)
                .responsiveContentWidth(.reading)
                .animation(AppAnimation.snappy, value: name.isEmpty)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
        .onAppear {
            name = settings.customAssistantName
            Task {
                try? await Task.sleep(for: .seconds(1.6))
                mood = .idle
            }
        }
    }

    private var previewName: String {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "lumi.name".localized() : trimmed
    }
}

// MARK: - Voice

struct VoiceSettingsView: View {

    @Environment(AppSettings.self) private var settings
    @Environment(SpeechSynthesizer.self) private var speech
    @Environment(\.localization) private var localization
    @Environment(\.haptics) private var haptics

    private var voices: [AVSpeechSynthesisVoice] {
        SpeechSynthesizer.voices(for: localization.language.code)
    }

    var body: some View {
        @Bindable var settings = settings

        VStack(spacing: 0) {
            PushedScreenHeader(titleKey: "settings.voice")
            ScrollView {
                VStack(spacing: AppSpacing.lg) {
                    SettingsGroup(titleKey: "voice.settings.speed", index: 0) {
                        HStack(spacing: AppSpacing.sm) {
                            Image(systemName: "tortoise.fill").foregroundStyle(AppColor.textSecondary)
                            Slider(value: $settings.speechRate, in: 0...1)
                                .tint(AppColor.brand)
                            Image(systemName: "hare.fill").foregroundStyle(AppColor.textSecondary)
                        }
                        .padding(AppSpacing.md)
                        SettingsDivider()
                        SettingsRow(symbol: speech.isSpeaking ? "stop.fill" : "play.fill", titleKey: "voice.settings.preview", showsChevron: false) {
                            speech.speak(String(format: "voice.settings.sample".localized(), settings.assistantName), id: nil)
                        }
                    }

                    SettingsGroup(titleKey: "voice.settings.behaviour", index: 1) {
                        SettingsToggleRow(symbol: "speaker.wave.2", titleKey: "settings.auto_read", isOn: $settings.autoReadReplies)
                        SettingsDivider()
                        SettingsToggleRow(symbol: "infinity", titleKey: "voice.auto_listen", isOn: $settings.voiceAutoListen)
                    }

                    SettingsGroup(titleKey: "voice.settings.voices", index: 2) {
                        voiceRow(name: "voice.settings.automatic".localized(), detail: nil, identifier: nil)
                        ForEach(voices, id: \.identifier) { voice in
                            SettingsDivider()
                            voiceRow(name: voice.name, detail: qualityText(voice.quality), identifier: voice.identifier)
                        }
                    }

                    Text("voice.settings.download_hint".localized())
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textTertiary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, AppSpacing.lg)
                }
                .padding(AppSpacing.md)
                .padding(.bottom, AppSpacing.xl)
                .responsiveContentWidth(.reading)
            }
        }
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
        .onDisappear { speech.stop() }
    }

    private func voiceRow(name: String, detail: String?, identifier: String?) -> some View {
        Button {
            haptics.play(.selection)
            settings.voiceIdentifier = identifier
            speech.speak(String(format: "voice.settings.sample".localized(), settings.assistantName), id: nil)
        } label: {
            HStack(spacing: AppSpacing.sm) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textPrimary)
                    if let detail {
                        Text(detail)
                            .font(AppFont.caption)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                }
                Spacer()
                if settings.voiceIdentifier == identifier {
                    Image(systemName: "checkmark")
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.brand)
                        .transition(.appPop)
                }
            }
            .padding(.horizontal, AppSpacing.md)
            .padding(.vertical, AppSpacing.sm)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle(pressedScale: 0.98, pressHaptic: nil))
        .animation(AppAnimation.snappy, value: settings.voiceIdentifier)
    }

    private func qualityText(_ quality: AVSpeechSynthesisVoiceQuality) -> String {
        switch quality {
        case .premium: "voice.quality.premium".localized()
        case .enhanced: "voice.quality.enhanced".localized()
        default: "voice.quality.default".localized()
        }
    }
}
