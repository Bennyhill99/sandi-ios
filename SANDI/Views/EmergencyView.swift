import SwiftUI

/// Full-screen SANDI lock screen shown while an alert is active.
struct EmergencyView: View {
    @EnvironmentObject private var emergency: EmergencyCoordinator
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var blocker: AppBlocker

    var body: some View {
        if let active = emergency.active {
            let accent = active.isTest ? Color.sandiMint : Color.sandiAlert
            ZStack {
                SandiBackground(glow: accent)
                VStack(spacing: 0) {
                    Spacer()
                    CharmView(size: 150, tint: accent, pulsing: active.alarmOn)
                    Text(active.isTest ? "Test alert" : "Alert active")
                        .font(.sandiDisplay)
                        .foregroundStyle(.white)
                        .padding(.top, 44)
                    Text("Started \(active.startedAt.formatted(date: .omitted, time: .shortened))")
                        .font(.sandiBody)
                        .foregroundStyle(Color.sandiSecondary)
                        .padding(.top, 8)

                    SandiCard {
                        VStack(alignment: .leading, spacing: 12) {
                            if active.isTest {
                                StatusLine(icon: "info.circle", text: "No one was contacted", on: true)
                            } else {
                                if settings.messageContactsEnabled { contactsStatus(active) }
                                if settings.shareLocationEnabled {
                                    StatusLine(icon: "location.fill", text: "Sharing live location", on: true)
                                }
                                if settings.lockEnabled {
                                    StatusLine(icon: blocker.isBlocking ? "lock.fill" : "lock.open",
                                               text: blocker.isBlocking ? "Banking apps blocked" : "App blocking unavailable",
                                               on: blocker.isBlocking)
                                }
                                if active.recordingURL != nil {
                                    StatusLine(icon: "record.circle", text: "Recording audio", on: true)
                                }
                            }
                            StatusLine(icon: active.alarmOn ? "speaker.wave.3.fill" : "speaker.slash.fill",
                                       text: active.alarmOn ? "Siren sounding" : "Siren off", on: active.alarmOn)
                        }
                    }
                    .padding(.top, 32)

                    Spacer()

                    if active.alarmOn {
                        Button("Silence siren") { emergency.silenceAlarm() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.bottom, 16)
                    }
                    Button(active.isTest ? "End test" : "I'm safe") {
                        Task { await emergency.markSafe() }
                    }
                    .buttonStyle(.sandiPrimary)
                    Text(active.isTest ? "Face ID or passcode required" : "Face ID or passcode required. Your contacts will be told you're safe.")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.sandiTertiary)
                        .padding(.top, 14)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
        }
    }

    @ViewBuilder
    private func contactsStatus(_ active: EmergencyCoordinator.ActiveEmergency) -> some View {
        if let error = active.sendError {
            StatusLine(icon: "exclamationmark.icloud", text: error, on: false)
        } else if active.deliveries.isEmpty {
            StatusLine(icon: "paperplane", text: "Alerting \(settings.contacts.count) contacts…", on: true)
        } else {
            ForEach(active.deliveries, id: \.phone) { d in
                let name = settings.contacts.first { $0.phone == d.phone }?.name ?? d.phone
                StatusLine(icon: "paperplane.fill", text: "\(name): \(d.status)", on: true)
            }
        }
    }
}

private struct StatusLine: View {
    let icon: String
    let text: String
    let on: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .frame(width: 24)
                .foregroundStyle(on ? Color.sandiMint : Color.sandiTertiary)
            Text(text).font(.body.weight(.medium)).foregroundStyle(.white)
        }
    }
}
