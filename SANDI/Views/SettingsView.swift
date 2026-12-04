import LocalAuthentication
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var pins: PINStore
    @AppStorage("sandi.showDeveloper") private var showDeveloper = true
    @State private var micGranted = false

    var body: some View {
        Form {
            Section("Your name") {
                TextField("Name", text: $settings.userName)
            }

            Section {
                NavigationLink(pins.hasPIN ? "Change SANDI PIN" : "Set up SANDI PIN") { ChangePINView() }
            } header: {
                Text("Security")
            } footer: {
                Text("After Face ID, your SANDI PIN is needed to turn off an alert. It's separate from your phone's passcode.")
            }

            Section {
                Toggle("Record audio in an emergency", isOn: $settings.recordingEnabled)
                    .onChange(of: settings.recordingEnabled) { _, on in
                        if on { Task { micGranted = await AudioController.requestMicrophonePermission() } }
                    }
            } footer: {
                Text("Recordings are saved on this phone only, in SANDI's Recordings folder.")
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
                Text("Pair a Bluetooth selfie remote in iOS Settings > Bluetooth first. While SANDI is open on screen, press the remote once to run a test alert, or twice quickly for an emergency. It doesn't work with the phone locked, and your phone's volume up button counts as a press too.")
            }

            Section {
                Toggle("Show charm simulator", isOn: $showDeveloper)
                Button("Run setup again") {
                    Task {
                        // Setup lets you choose a new PIN, so it needs the phone's owner.
                        let context = LAContext()
                        var error: NSError?
                        if !context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
                            settings.hasOnboarded = false
                        } else if (try? await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                                    localizedReason: "Confirm it's you to run setup again")) == true {
                            settings.hasOnboarded = false
                        }
                    }
                }
            } header: {
                Text("Demo")
            }
        }
        .scrollContentBackground(.hidden)
        .background(SandiBackground())
        .navigationTitle("Settings")
    }
}
