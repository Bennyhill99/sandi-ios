import FamilyControls
import SwiftUI

struct BlockedAppsView: View {
    @EnvironmentObject private var blocker: AppBlocker
    @State private var showingPicker = false

    var body: some View {
        List {
            Section {
                Text("Choose your banking and payment apps. In an emergency SANDI blocks them until you unlock SANDI with Face ID or your passcode.")
                    .foregroundStyle(.secondary)
            }
            if blocker.isAuthorized {
                Section {
                    Button("Choose apps (\(blocker.pickedCount) selected)") { showingPicker = true }
                }
                if blocker.isBlocking {
                    Section {
                        Label("Apps are blocked right now", systemImage: "lock.fill")
                            .foregroundStyle(Color.sandiRed)
                    }
                }
            } else {
                Section {
                    Button("Allow Screen Time access") { Task { await blocker.requestAuthorization() } }
                } footer: {
                    Text("Needs the Family Controls capability, which requires a paid Apple Developer account.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(SandiBackground())
        .navigationTitle("Apps to block")
        .familyActivityPicker(isPresented: $showingPicker, selection: $blocker.selection)
    }
}
