import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var dongle: DongleManager
    @EnvironmentObject private var blocker: AppBlocker
    @EnvironmentObject private var emergency: EmergencyCoordinator

    @AppStorage("sandi.showDeveloper") private var showDeveloper = true

    var body: some View {
        NavigationStack {
            ZStack {
                SandiBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        HStack {
                            SandiLogo(markSize: 30, showWordmark: false)
                            Text("SANDI")
                                .font(.system(size: 20, weight: .light))
                                .tracking(6)
                            Spacer()
                            NavigationLink { SettingsView() } label: {
                                Image(systemName: "gearshape")
                                    .font(.title3)
                                    .foregroundStyle(Color.sandiSecondary)
                            }
                        }
                        .padding(.bottom, 8)

                        CharmStatus()
                            .padding(.vertical, 12)

                        Button("Run a test alert") { emergency.trigger(test: true) }
                            .buttonStyle(.sandiPrimary)
                        Text("Runs the alarm and lock screen without contacting anyone")
                            .font(.footnote)
                            .foregroundStyle(Color.sandiTertiary)
                            .padding(.bottom, 12)

                        NavigationLink { ContactsView() } label: {
                            RowCard(icon: "person.2.fill", title: "Emergency contacts",
                                    detail: "\(settings.contacts.count) in your trusted circle")
                        }
                        NavigationLink { ActivationSettingsView() } label: {
                            RowCard(icon: "slider.horizontal.3", title: "What your charm activates",
                                    detail: activationSummary)
                        }
                        NavigationLink { BlockedAppsView() } label: {
                            RowCard(icon: "lock.app.dashed", title: "Apps to block",
                                    detail: blocker.isAuthorized ? "\(blocker.pickedCount) chosen" : "Needs Screen Time access")
                        }

                        if !emergency.lastSafeReport.isEmpty {
                            SandiCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("Last \"I'm safe\" message").font(.sandiCardTitle)
                                    ForEach(emergency.lastSafeReport, id: \.phone) { d in
                                        Text("\(d.phone): \(d.status)").font(.subheadline)
                                            .foregroundStyle(Color.sandiSecondary)
                                    }
                                }
                            }
                        }

                        if settings.selfieRemoteEnabled { SelfieRemoteCard().padding(.top, 12) }
                        if showDeveloper { SimulatorCard().padding(.top, 12) }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 32)
                    .buttonStyle(.plain)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var activationSummary: String {
        var parts: [String] = []
        if settings.sirenEnabled { parts.append("siren") }
        if settings.lockEnabled { parts.append("lock") }
        if settings.messageContactsEnabled { parts.append("message") }
        if settings.shareLocationEnabled { parts.append("location") }
        if settings.recordingEnabled { parts.append("record") }
        return parts.isEmpty ? "Nothing turned on" : parts.joined(separator: " · ").capitalizedFirst
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// Big charm with connection status underneath.
private struct CharmStatus: View {
    @EnvironmentObject private var dongle: DongleManager

    var body: some View {
        VStack(spacing: 18) {
            CharmView(size: 170, tint: connected ? Color(red: 0.47, green: 0.55, blue: 0.52) : Color(white: 0.35))
                .padding(.vertical, 30)
            HStack(spacing: 8) {
                Circle().fill(connected ? Color.sandiMint : Color.orange).frame(width: 8, height: 8)
                Text(statusText).font(.sandiCardTitle)
            }
            HStack(spacing: 16) {
                if let battery = dongle.battery {
                    Label("\(battery)%", systemImage: battery < 25 ? "battery.25" : "battery.75")
                        .foregroundStyle(battery < 25 ? AnyShapeStyle(Color.orange) : AnyShapeStyle(Color.sandiSecondary))
                }
                if let heard = dongle.lastHeard {
                    Text("Heard \(heard.formatted(.relative(presentation: .named)))")
                        .foregroundStyle(Color.sandiSecondary)
                }
            }
            .font(.footnote)
            if let error = dongle.lastError {
                Text(error).font(.caption).foregroundStyle(.orange)
            }
            if dongle.isPaired {
                Button("Forget charm") { dongle.forget() }
                    .font(.footnote)
                    .foregroundStyle(Color.sandiTertiary)
            } else if dongle.status != .searching {
                Button("Link your charm") { dongle.startPairing() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.sandiMint)
            }
        }
    }

    private var connected: Bool { dongle.status == .connected }

    private var statusText: String {
        switch dongle.status {
        case .bluetoothOff: "Bluetooth is off"
        case .unauthorized: "Allow Bluetooth in Settings"
        case .notPaired: "No charm linked"
        case .searching: "Looking for your charm…"
        case .connecting: "Connecting…"
        case .connected: "Armed and ready"
        case .disconnected: "Charm out of range"
        }
    }
}

struct RowCard: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        SandiCard {
            HStack(spacing: 16) {
                IconBadge(systemName: icon, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.sandiCardTitle).foregroundStyle(.white)
                    Text(detail).font(.subheadline).foregroundStyle(Color.sandiSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Color.sandiTertiary)
            }
        }
    }
}

private struct SelfieRemoteCard: View {
    @EnvironmentObject private var remote: SelfieRemoteListener

    var body: some View {
        SandiCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Circle().fill(remote.isListening ? Color.sandiMint : Color.orange).frame(width: 8, height: 8)
                    Text(remote.isListening ? "Selfie remote ready" : "Selfie remote paused").font(.sandiCardTitle)
                }
                Text("Keep SANDI open. Press once to test, twice quickly for an emergency.")
                    .font(.footnote).foregroundStyle(Color.sandiSecondary)
                if let press = remote.lastPress {
                    Text("Last press \(press.formatted(.relative(presentation: .named)))")
                        .font(.caption).foregroundStyle(Color.sandiTertiary)
                }
            }
        }
    }
}

private struct SimulatorCard: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        SandiCard {
            VStack(alignment: .leading, spacing: 14) {
                Text("Demo: charm simulator").font(.sandiCardTitle)
                Text("Sends signed charm messages through the same checks as real Bluetooth.")
                    .font(.footnote).foregroundStyle(Color.sandiSecondary)
                HStack(spacing: 10) {
                    simButton("Panic", .panic, color: .sandiAlert)
                    simButton("Test", .test, color: .sandiMint)
                    simButton("Battery 23%", .heartbeat, color: .white.opacity(0.7), battery: 23)
                }
            }
        }
    }

    private func simButton(_ title: String, _ type: DongleMessageType, color: Color, battery: UInt8 = 87) -> some View {
        Button(title) { model.simulator.send(type, battery: battery) }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .overlay(Capsule().stroke(color.opacity(0.5)))
    }
}

/// The same toggles as setup, for changing later.
struct ActivationSettingsView: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        ZStack {
            SandiBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SandiHeading(title: "What your charm activates", subtitle: nil)
                        .padding(.bottom, 14)
                    FeatureToggleCard(icon: "light.beacon.max", title: "Loud siren alarm",
                                      subtitle: "A loud siren sounds from your phone to draw attention.",
                                      isOn: $settings.sirenEnabled)
                    FeatureToggleCard(icon: "lock", title: "Lock my phone",
                                      subtitle: "SANDI locks the screen and blocks your banking apps.",
                                      isOn: $settings.lockEnabled)
                    FeatureToggleCard(icon: "message", title: "Message my emergency contacts",
                                      subtitle: "Sends an alert to your trusted circle.",
                                      isOn: $settings.messageContactsEnabled)
                    FeatureToggleCard(icon: "mappin.and.ellipse", title: "Share my location",
                                      subtitle: "Your phone and charm stream their live position to your trusted circle.",
                                      isOn: $settings.shareLocationEnabled)
                    FeatureToggleCard(icon: "waveform", title: "Record audio",
                                      subtitle: "Records what's happening, saved on this phone only.",
                                      isOn: $settings.recordingEnabled)
                }
                .padding(24)
            }
        }
    }
}
