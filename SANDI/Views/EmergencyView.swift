import SwiftUI

/// Full-screen SANDI lock screen shown during an emergency.
struct EmergencyView: View {
    @EnvironmentObject private var emergency: EmergencyCoordinator
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var blocker: AppBlocker

    var body: some View {
        if let active = emergency.active {
            ZStack {
                (active.isTest ? Color.orange : Color.sandiRed).ignoresSafeArea()
                VStack(spacing: 24) {
                    Spacer()
                    Image(systemName: active.isTest ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
                        .font(.system(size: 72))
                    Text(active.isTest ? "Test alert" : "Emergency alert active")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                    Text("Started \(active.startedAt.formatted(date: .omitted, time: .shortened))")
                        .font(.headline)

                    VStack(alignment: .leading, spacing: 10) {
                        if active.isTest {
                            StatusLine(icon: "info.circle", text: "No one was contacted")
                        } else {
                            contactsStatus(active)
                            StatusLine(icon: "location.fill", text: "Sharing live location")
                            StatusLine(icon: blocker.isBlocking ? "lock.fill" : "lock.open",
                                       text: blocker.isBlocking ? "Banking apps blocked" : "No apps blocked")
                            if active.recordingURL != nil {
                                StatusLine(icon: "record.circle", text: "Recording audio")
                            }
                        }
                        StatusLine(icon: active.alarmOn ? "speaker.wave.3.fill" : "speaker.slash.fill",
                                   text: active.alarmOn ? "Alarm sounding" : "Alarm silenced")
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.black.opacity(0.2), in: RoundedRectangle(cornerRadius: 16))

                    Spacer()

                    if active.alarmOn {
                        Button("Silence alarm") { emergency.silenceAlarm() }
                            .buttonStyle(.bordered)
                            .tint(.white)
                    }
                    Button {
                        Task { await emergency.markSafe() }
                    } label: {
                        Text(active.isTest ? "End test" : "I'm safe")
                            .font(.title2.bold())
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .background(.white, in: Capsule())
                    .foregroundStyle(active.isTest ? Color.orange : Color.sandiRed)
                    Text("Face ID or passcode required")
                        .font(.footnote)
                }
                .padding(24)
                .foregroundStyle(.white)
            }
        }
    }

    @ViewBuilder
    private func contactsStatus(_ active: EmergencyCoordinator.ActiveEmergency) -> some View {
        if let error = active.sendError {
            StatusLine(icon: "exclamationmark.icloud", text: error)
        } else if active.deliveries.isEmpty {
            StatusLine(icon: "paperplane", text: "Alerting \(settings.contacts.count) contacts…")
        } else {
            ForEach(active.deliveries, id: \.phone) { d in
                let name = settings.contacts.first { $0.phone == d.phone }?.name ?? d.phone
                StatusLine(icon: "paperplane.fill", text: "\(name): \(d.status)")
            }
        }
    }
}

private struct StatusLine: View {
    let icon: String
    let text: String

    var body: some View {
        Label(text, systemImage: icon).font(.body.weight(.medium))
    }
}
