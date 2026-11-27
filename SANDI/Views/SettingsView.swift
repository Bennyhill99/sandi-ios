import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @AppStorage("sandi.showDeveloper") private var showDeveloper = true
    @State private var micGranted = false

    var body: some View {
        Form {
            Section("Your name") {
                TextField("Name", text: $settings.userName)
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
                Toggle("Show charm simulator", isOn: $showDeveloper)
                Button("Run setup again") { settings.hasOnboarded = false }
            } header: {
                Text("Demo")
            }
        }
        .scrollContentBackground(.hidden)
        .background(SandiBackground())
        .navigationTitle("Settings")
    }
}
