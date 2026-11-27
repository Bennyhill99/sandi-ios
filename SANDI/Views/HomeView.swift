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
            List {
                Section {
                    DongleStatusCard()
                }

                Section {
                    Button {
                        emergency.trigger(test: true)
                    } label: {
                        Label("Run a test alert", systemImage: "checkmark.shield")
                    }
                } footer: {
                    Text("Runs the alarm and lock screen without contacting anyone.")
                }

                Section("Your emergency plan") {
                    NavigationLink { ContactsView() } label: {
                        Label("Emergency contacts", systemImage: "person.2")
                            .badge(settings.contacts.count)
                    }
                    NavigationLink { BlockedAppsView() } label: {
                        Label("Apps to block", systemImage: "lock.app.dashed")
                            .badge(blocker.pickedCount)
                    }
                    NavigationLink { SettingsView() } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }

                if !emergency.lastSafeReport.isEmpty {
                    Section("Last \"I'm safe\" message") {
                        ForEach(emergency.lastSafeReport, id: \.phone) { d in
                            LabeledContent(d.phone, value: d.status)
                        }
                    }
                }

                if showDeveloper {
                    Section {
                        Button("Simulate dongle: PANIC") { model.simulator.send(.panic) }
                            .foregroundStyle(Color.sandiRed)
                        Button("Simulate dongle: test press") { model.simulator.send(.test) }
                        Button("Simulate dongle: heartbeat (battery 23%)") { model.simulator.send(.heartbeat, battery: 23) }
                    } header: {
                        Text("Demo: dongle simulator")
                    } footer: {
                        Text("Sends signed dongle messages through the same checks as real Bluetooth messages.")
                    }
                }
            }
            .navigationTitle("SANDI")
        }
    }
}

struct DongleStatusCard: View {
    @EnvironmentObject private var dongle: DongleManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: icon)
                    .font(.title)
                    .foregroundStyle(color)
                VStack(alignment: .leading) {
                    Text("SANDI dongle").font(.headline)
                    Text(statusText).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if let battery = dongle.battery {
                    Label("\(battery)%", systemImage: battery < 25 ? "battery.25" : "battery.75")
                        .foregroundStyle(battery < 25 ? AnyShapeStyle(Color.orange) : AnyShapeStyle(.secondary))
                        .font(.subheadline)
                }
            }
            if let heard = dongle.lastHeard {
                Text("Last heard \(heard.formatted(.relative(presentation: .named)))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let error = dongle.lastError {
                Text(error).font(.caption).foregroundStyle(.orange)
            }
            if dongle.isPaired {
                Button("Forget dongle", role: .destructive) { dongle.forget() }
                    .font(.footnote)
            } else {
                Button("Pair dongle") { dongle.startPairing() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.vertical, 4)
    }

    private var statusText: String {
        switch dongle.status {
        case .bluetoothOff: "Bluetooth is off"
        case .unauthorized: "Bluetooth permission needed (Settings > SANDI)"
        case .notPaired: "Not paired"
        case .searching: "Searching…"
        case .connecting: "Connecting…"
        case .connected: "Connected and protecting you"
        case .disconnected: "Out of range, will reconnect automatically"
        }
    }

    private var icon: String {
        dongle.status == .connected ? "checkmark.shield.fill" : "exclamationmark.shield"
    }

    private var color: Color {
        dongle.status == .connected ? .green : .orange
    }
}
