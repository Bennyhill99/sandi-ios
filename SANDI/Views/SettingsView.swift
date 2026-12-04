import FamilyControls
import LocalAuthentication
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var pins: PINStore
    @EnvironmentObject private var dongle: DongleManager
    @EnvironmentObject private var blocker: AppBlocker
    @AppStorage("sandi.showDeveloper") private var showDeveloper = true
    @State private var confirmingReset = false
    @State private var confirmingForget = false

    /// The standard "tell a friend" message. Add the shop link and discount code once they exist.
    static let referralMessage = "I use SANDI to help keep me safe. It's a small charm that alerts my emergency contacts if I ever need help. Get 10% off your own SANDI charm with my recommendation."

    var body: some View {
        Form {
            Section("Your name") {
                TextField("Name", text: $settings.userName)
                    .textContentType(.name)
            }

            Section {
                NavigationLink {
                    ContactsView()
                } label: {
                    LabeledContent("Manage emergency contacts", value: "\(settings.contacts.count)")
                }
            }

            Section {
                NavigationLink(pins.hasPIN ? "Change SANDI SAFE CODE" : "Set up SANDI SAFE CODE") { ChangePINView() }
            } header: {
                Text("Security")
            } footer: {
                Text("When SANDI locks your phone, you need Face ID or your passcode plus your SANDI SAFE CODE to unlock it. It's separate from your phone's passcode.")
            }

            Section {
                if dongle.isPaired {
                    Button("Forget my charm", role: .destructive) { confirmingForget = true }
                } else {
                    Button("Link your charm") { dongle.startPairing() }
                }
            } header: {
                Text("Charm")
            }

            Section {
                Toggle("Record audio in an emergency", isOn: $settings.recordingEnabled)
                    .onChange(of: settings.recordingEnabled) { _, on in
                        if on { Task { _ = await AudioController.requestMicrophonePermission() } }
                    }
            } footer: {
                Text("Recordings are saved on this phone only, in SANDI's Recordings folder.")
            }

            Section {
                ShareLink(item: Self.referralMessage) {
                    Label("Tell a friend about SANDI", systemImage: "gift")
                }
            } footer: {
                Text("Your friend gets 10% off their SANDI charm.")
            }

            Section {
                TextField("https://…", text: $settings.serverURL)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } header: {
                Text("Alert server")
            } footer: {
                Text(settings.serverURL.isEmpty
                     ? "Demo mode: alerts are shown on screen but no texts are sent."
                     : "Texts are sent through this SANDI server.")
            }

            Section {
                Toggle("Use a selfie remote as the charm", isOn: $settings.selfieRemoteEnabled)
            } header: {
                Text("Demo charm")
            } footer: {
                Text("Pair a Bluetooth selfie remote in iOS Settings > Bluetooth first. While SANDI is open on screen, press the remote once to run a test alert, or twice quickly for an emergency. During an alert, press twice to cancel it (not in the first 5 seconds). It doesn't work with the phone locked, and your phone's volume up button counts as a press too.")
            }

            Section {
                Toggle("Show charm simulator", isOn: $showDeveloper)
                Button("Run setup again") {
                    Task { if await confirmOwner("Confirm it's you to run setup again") { settings.hasOnboarded = false } }
                }
                Button("Reset app to first install", role: .destructive) { confirmingReset = true }
            } header: {
                Text("Testing")
            } footer: {
                Text("\"Run setup again\" keeps your contacts, code and charm. \"Reset app\" clears everything, including your SANDI SAFE CODE and linked charm, so you see setup exactly as a new user would.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(SandiBackground())
        .navigationTitle("Settings")
        .confirmationDialog("Forget your charm? You'll need to link it again.", isPresented: $confirmingForget,
                            titleVisibility: .visible) {
            Button("Forget charm", role: .destructive) { dongle.forget() }
        }
        .confirmationDialog("Reset SANDI? This deletes your contacts, settings, SANDI SAFE CODE and linked charm.",
                            isPresented: $confirmingReset, titleVisibility: .visible) {
            Button("Reset app", role: .destructive) {
                Task {
                    guard await confirmOwner("Confirm it's you to reset SANDI") else { return }
                    dongle.forget()
                    blocker.unblock()
                    blocker.selection = FamilyActivitySelection()
                    pins.removePIN()
                    settings.resetAll()
                }
            }
        }
    }

    /// Face ID or the phone's passcode. Settings that change who can end an alert need the owner.
    private func confirmOwner(_ reason: String) async -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) == true
    }
}
