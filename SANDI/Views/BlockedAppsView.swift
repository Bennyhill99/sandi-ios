import FamilyControls
import SwiftUI

struct BlockedAppsView: View {
    @EnvironmentObject private var blocker: AppBlocker
    @State private var showingPicker = false

    var body: some View {
        List {
            Section {
                Text("The SANDI SAFE screen covers SANDI, but iOS lets someone swipe away to other apps. Choose your banking and payment apps and SANDI blocks them too, until you unlock with Face ID and your SANDI SAFE CODE.")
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
        .navigationTitle("Banking apps")
        .familyActivityPicker(isPresented: $showingPicker, selection: $blocker.selection)
    }
}
