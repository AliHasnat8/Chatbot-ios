//
//  ConnectedAppsView.swift
//  Lumi
//
//  "Connected apps": what Lumi may use on this iPhone, connected ones first,
//  each with its status and a Connect button that asks for permission (or
//  opens Settings when it was turned off).
//

import AVFoundation
import EventKit
import Localize_Swift
import Speech
import SwiftUI
import UIKit

struct ConnectedAppsView: View {

    @Environment(CalendarService.self) private var calendar
    @Environment(SpeechRecognizer.self) private var recognizer
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.haptics) private var haptics

    @State private var query = ""
    @State private var refreshTick = 0

    private enum Status: Equatable {
        case connected
        case available
        case turnedOff
    }

    private struct Connector: Identifiable {
        let id: String
        let symbol: String
        let tint: Color
        let titleKey: String
        let detailKey: String
        let status: Status
        let connect: () -> Void
    }

    private var connectors: [Connector] {
        _ = refreshTick
        return [
            Connector(id: "calendar", symbol: "calendar", tint: AppColor.danger, titleKey: "connect.calendar", detailKey: "connect.calendar.detail",
                      status: status(calendar.eventsAccess)) { Task { await calendar.requestEvents() } },
            Connector(id: "reminders", symbol: "checklist", tint: AppColor.chipOrange, titleKey: "connect.reminders", detailKey: "connect.reminders.detail",
                      status: status(calendar.remindersAccess)) { Task { await calendar.requestReminders() } },
            Connector(id: "photos", symbol: "photo.on.rectangle", tint: AppColor.chipYellow, titleKey: "connect.photos", detailKey: "connect.photos.detail",
                      status: .connected) {},
            Connector(id: "files", symbol: "folder.fill", tint: AppColor.chipBlue, titleKey: "connect.files", detailKey: "connect.files.detail",
                      status: .connected) {},
            Connector(id: "camera", symbol: "camera.fill", tint: AppColor.textSecondary, titleKey: "connect.camera", detailKey: "connect.camera.detail",
                      status: cameraStatus) { requestCamera() },
            Connector(id: "voice", symbol: "waveform", tint: AppColor.premium, titleKey: "connect.voice", detailKey: "connect.voice.detail",
                      status: voiceStatus) { Task { _ = await recognizer.requestAuthorization(); refreshTick += 1 } }
        ]
    }

    private var filtered: [Connector] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return connectors }
        return connectors.filter { $0.titleKey.localized().localizedCaseInsensitiveContains(trimmed) }
    }

    var body: some View {
        VStack(spacing: 0) {
            PushedScreenHeader(titleKey: "connect.title")

            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.lg) {
                    Text("connect.subtitle".localized())
                        .font(AppFont.subheadline)
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.horizontal, AppSpacing.xs)
                        .entrance(.slideUp(distance: 10))

                    SearchField(text: $query, promptKey: "connect.search")
                        .entrance(.slideUp(distance: 10), delay: 0.05)

                    group(titleKey: "connect.section.connected", items: filtered.filter { $0.status == .connected }, index: 1)
                    group(titleKey: "connect.section.available", items: filtered.filter { $0.status != .connected }, index: 2)

                    Label("connect.privacy".localized(), systemImage: "lock.shield")
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textTertiary)
                        .padding(.horizontal, AppSpacing.xs)
                }
                .padding(AppSpacing.md)
                .responsiveContentWidth(.reading)
            }
            .scrollIndicators(.hidden)
        }
        .background(AppColor.backgroundGrouped.ignoresSafeArea())
        .animation(AppAnimation.bouncy, value: connectors.map(\.status))
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                calendar.refreshAccess()
                refreshTick += 1
            }
        }
    }

    @ViewBuilder
    private func group(titleKey: String, items: [Connector], index: Int) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                SectionLabel(key: titleKey)
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { offset, item in
                        row(item)
                            .transition(.asymmetric(insertion: .opacity.combined(with: .move(edge: .top)), removal: .opacity))
                        if offset < items.count - 1 {
                            Rectangle().fill(AppColor.separator).frame(height: 0.5).padding(.leading, Responsive.size(64))
                        }
                    }
                }
                .background(AppColor.surface, in: RoundedRectangle(cornerRadius: AppRadius.lg, style: .continuous))
            }
            .entrance(.slideUp(distance: 16), index: index, step: 0.06)
        }
    }

    private func row(_ item: Connector) -> some View {
        HStack(spacing: AppSpacing.sm) {
            Image(systemName: item.symbol)
                .font(.system(size: Responsive.size(17), weight: .semibold))
                .foregroundStyle(AppColor.textOnBrand)
                .frame(width: Responsive.size(36), height: Responsive.size(36))
                .background(item.tint, in: RoundedRectangle(cornerRadius: AppRadius.sm, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(item.titleKey.localized())
                    .font(AppFont.bodyMedium)
                    .foregroundStyle(AppColor.textPrimary)
                Text(item.detailKey.localized())
                    .font(AppFont.caption)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: AppSpacing.xs)
            switch item.status {
            case .connected:
                Image(systemName: "checkmark.circle.fill")
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.success)
                    .transition(.scale.combined(with: .opacity))
            case .available:
                Button {
                    haptics.play(.buttonRelease)
                    item.connect()
                } label: {
                    Text("connect.action".localized())
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textOnBrand)
                        .padding(.horizontal, AppSpacing.md)
                        .padding(.vertical, 7)
                        .background(AppColor.brand, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.92))
            case .turnedOff:
                Button {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                } label: {
                    Text("connect.settings".localized())
                        .font(AppFont.subheadlineMedium)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, AppSpacing.md)
                        .padding(.vertical, 7)
                        .background(AppColor.surfaceRaised, in: Capsule())
                }
                .buttonStyle(PressableStyle(pressedScale: 0.92))
            }
        }
        .padding(AppSpacing.sm)
    }

    // MARK: - Status

    private func status(_ access: CalendarService.Access) -> Status {
        switch access {
        case .granted: .connected
        case .notDetermined: .available
        case .denied: .turnedOff
        }
    }

    private var cameraStatus: Status {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .connected
        case .notDetermined: .available
        default: .turnedOff
        }
    }

    private var voiceStatus: Status {
        let speech = SFSpeechRecognizer.authorizationStatus()
        let microphone = AVAudioApplication.shared.recordPermission
        if speech == .authorized, microphone == .granted { return .connected }
        if speech == .denied || speech == .restricted || microphone == .denied { return .turnedOff }
        return .available
    }

    private func requestCamera() {
        Task {
            _ = await AVCaptureDevice.requestAccess(for: .video)
            refreshTick += 1
        }
    }
}
