import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var dongle: DongleManager
    @EnvironmentObject private var emergency: EmergencyCoordinator

    @AppStorage("sandi.showDeveloper") private var showDeveloper = true

    var body: some View {
        NavigationStack {
            ZStack {
                SandiBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        ZStack {
                            SandiLogo(markSize: 34)
                            HStack {
                                Spacer()
                                NavigationLink { SettingsView() } label: {
                                    Image(systemName: "gearshape.fill")
                                        .font(.system(size: 22, weight: .medium))
                                        .foregroundStyle(.white)
                                        .frame(width: 48, height: 48)
                                        .background(Color.white.opacity(0.1), in: Circle())
                                        .overlay(Circle().stroke(Color.sandiCardBorder))
                                }
                                .accessibilityLabel("Settings")
                            }
                        }
                        .padding(.bottom, 8)

                        CharmStatus()
                            .padding(.bottom, 12)

                        NavigationLink { ActivationSettingsView() } label: {
                            RowCard(icon: "slider.horizontal.3", title: "What your charm activates",
                                    detail: ActivationOptions.summary(settings))
                        }
                        NavigationLink { ContactsView() } label: {
                            RowCard(icon: "person.2.fill", title: "Emergency contacts",
                                    detail: contactsSummary)
                        }
                        RowCard(icon: batteryIcon, title: "Battery", detail: batteryText, showChevron: false)

                        Button("Run a test alert") { emergency.trigger(test: true) }
                            .buttonStyle(.sandiPrimary)
                            .padding(.top, 12)
                        Text("Runs the alarm and lock screen without contacting anyone")
                            .font(.footnote)
                            .foregroundStyle(Color.sandiTertiary)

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

    private var contactsSummary: String {
        switch settings.contacts.count {
        case 0: "No contacts selected yet"
        case 1: "1 contact selected"
        case let n: "\(n) contacts selected"
        }
    }

    private var batteryText: String {
        // Demo: a selfie remote can't report its battery, so show what a healthy charm looks like.
        if settings.selfieRemoteEnabled && dongle.battery == nil { return "Your charm has a healthy battery" }
        guard let battery = dongle.battery else {
            return dongle.isPaired ? "Battery level not known yet" : "Link your charm to see its battery"
        }
        return battery < 25
            ? "Your charm's battery is low (\(battery)%)"
            : "Your charm has a healthy battery"
    }

    private var batteryIcon: String {
        if settings.selfieRemoteEnabled && dongle.battery == nil { return "battery.100" }
        guard let battery = dongle.battery else { return "battery.50" }
        return battery < 25 ? "battery.25" : "battery.100"
    }
}

/// Welcome line, a small charm and whether it's linked.
private struct CharmStatus: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var dongle: DongleManager
    @EnvironmentObject private var remote: SelfieRemoteListener

    var body: some View {
        VStack(spacing: 10) {
            Text(welcome)
                .font(.sandiTitle)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.bottom, 6)
            HStack(spacing: 16) {
                CharmView(size: 56, pulsing: dongle.status == .searching, dimmed: !linked)
                VStack(alignment: .leading, spacing: 4) {
                    Text(headline).font(.sandiCardTitle).foregroundStyle(.white)
                    HStack(spacing: 6) {
                        Circle().fill(connected ? Color.sandiMint : Color.orange).frame(width: 8, height: 8)
                        Text(statusText).font(.subheadline).foregroundStyle(Color.sandiSecondary)
                    }
                    if !linked && dongle.status != .searching {
                        Button("Link your charm") { dongle.startPairing() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.sandiMint)
                    }
                }
                Spacer()
            }
            if let error = dongle.lastError {
                Text(error).font(.caption).foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var welcome: String {
        let first = settings.userName.split(separator: " ").first.map(String.init) ?? ""
        return first.isEmpty ? "Welcome" : "Welcome \(first)"
    }

    /// In selfie-remote demo mode the remote stands in for the charm, so show it as linked.
    private var usingRemote: Bool { settings.selfieRemoteEnabled && !dongle.isPaired }
    private var linked: Bool { dongle.isPaired || settings.selfieRemoteEnabled }
    private var connected: Bool { usingRemote ? remote.isListening : dongle.status == .connected }

    private var headline: String {
        linked ? "Your charm is linked" : "Your charm isn't linked"
    }

    private var statusText: String {
        if usingRemote { return remote.isListening ? "Armed and ready" : "Open SANDI to arm your charm" }
        return switch dongle.status {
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
    var showChevron = true

    var body: some View {
        SandiCard {
            HStack(spacing: 16) {
                IconBadge(systemName: icon, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.sandiCardTitle).foregroundStyle(.white)
                    Text(detail).font(.subheadline).foregroundStyle(Color.sandiSecondary)
                }
                Spacer()
                if showChevron {
                    Image(systemName: "chevron.right").foregroundStyle(Color.sandiTertiary)
                }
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
                Text("Keep SANDI open. Press once to test, twice quickly for an emergency. During an alert, press twice to cancel it.")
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
