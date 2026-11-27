import SwiftUI

/// First-run setup: name, permissions, contacts and apps to block.
struct OnboardingView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var blocker: AppBlocker
    @EnvironmentObject private var location: LocationService

    @State private var notificationsGranted = false
    @State private var micGranted = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Welcome to SANDI").font(.largeTitle.bold())
                        Text("Press your SANDI dongle in an emergency and your phone sounds an alarm, alerts your emergency contacts with your live location, and locks down the apps you choose.")
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 8)
                }

                Section("Your name") {
                    TextField("Shown to your contacts in alerts", text: $settings.userName)
                        .textContentType(.name)
                }

                Section {
                    PermissionRow(title: "Notifications and alarm", granted: notificationsGranted) {
                        notificationsGranted = await NotificationService.requestPermission()
                    }
                    PermissionRow(title: "Location", granted: location.authorization == .authorizedAlways
                                  || location.authorization == .authorizedWhenInUse) {
                        location.requestPermission()
                    }
                    PermissionRow(title: "Screen Time (to block apps)", granted: blocker.isAuthorized) {
                        await blocker.requestAuthorization()
                    }
                    PermissionRow(title: "Microphone (optional, for recording)", granted: micGranted) {
                        micGranted = await AudioController.requestMicrophonePermission()
                    }
                } header: {
                    Text("Permissions")
                } footer: {
                    Text("Bluetooth permission is requested when you pair your dongle.")
                }

                Section("Set up") {
                    NavigationLink("Emergency contacts (\(settings.contacts.count))") { ContactsView() }
                    NavigationLink("Apps to block (\(blocker.pickedCount))") { BlockedAppsView() }
                }

                Section {
                    Button("Finish setup") { settings.hasOnboarded = true }
                        .frame(maxWidth: .infinity)
                        .disabled(settings.contacts.isEmpty)
                } footer: {
                    if settings.contacts.isEmpty { Text("Add at least one emergency contact to continue.") }
                }
            }
            .navigationTitle("Setup")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct PermissionRow: View {
    let title: String
    let granted: Bool
    let request: () async -> Void

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            if granted {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            } else {
                Button("Allow") { Task { await request() } }
                    .buttonStyle(.bordered)
            }
        }
    }
}
