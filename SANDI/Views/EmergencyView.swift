import SwiftUI

/// Full-screen SANDI lock screen shown while an alert is active.
struct EmergencyView: View {
    @EnvironmentObject private var emergency: EmergencyCoordinator
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var blocker: AppBlocker
    @EnvironmentObject private var pins: PINStore

    var body: some View {
        if emergency.active != nil, emergency.awaitingPIN {
            PINEntryStep()
        } else if let active = emergency.active {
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
                    Text(requirementText(active))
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

    private func requirementText(_ active: EmergencyCoordinator.ActiveEmergency) -> String {
        let check = pins.hasPIN ? "Face ID and your SANDI SAFE CODE required." : "Face ID or passcode required."
        return active.isTest ? check : check + " Your contacts will be told you're safe."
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

/// Second step of ending an emergency: the SANDI PIN, after Face ID.
private struct PINEntryStep: View {
    @EnvironmentObject private var emergency: EmergencyCoordinator
    @EnvironmentObject private var pins: PINStore
    @State private var entry = ""
    @State private var message: String?
    @State private var isError = false
    @State private var lockedUntil: Date?
    @State private var checking = false

    var body: some View {
        let accent = emergency.active?.isTest == true ? Color.sandiMint : Color.sandiAlert
        ZStack {
            SandiBackground(glow: accent)
            VStack(spacing: 0) {
                CharmView(size: 64, tint: accent, pulsing: emergency.active?.alarmOn == true)
                    .frame(height: 110)
                Text("Enter your SANDI SAFE CODE")
                    .font(.sandiTitle)
                    .foregroundStyle(.white)
                Text(emergency.active?.isTest == true ? "This ends the test." : "This ends the alert and tells your contacts you're safe.")
                    .font(.sandiBody)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Color.sandiSecondary)
                    .padding(.top, 10)
                Spacer(minLength: 24)
                PINPad(entry: $entry, message: message, isError: isError,
                       disabled: checking || lockedUntil != nil, onComplete: submit)
                Spacer(minLength: 12)
                Button("Cancel") { emergency.cancelPIN() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.sandiSecondary)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 24)
        }
        .onAppear {
            if let until = pins.lockedUntil, until > Date() { lock(until) }
        }
    }

    private func submit(_ pin: String) {
        checking = true
        isError = false
        Task {
            let result = await emergency.submitPIN(pin)
            try? await Task.sleep(for: .milliseconds(200))
            checking = false
            entry = ""
            switch result {
            case .correct: break
            case .wrong(let left):
                message = "Wrong code. \(left) \(left == 1 ? "try" : "tries") left."
                isError = true
            case .locked(let until):
                isError = true
                lock(until)
            }
        }
    }

    private func lock(_ until: Date) {
        lockedUntil = until
        message = "Too many wrong tries. Try again at \(until.formatted(date: .omitted, time: .standard))."
        Task {
            try? await Task.sleep(for: .seconds(max(0, until.timeIntervalSinceNow)))
            lockedUntil = nil
            isError = false
            message = "Try again."
        }
    }
}
