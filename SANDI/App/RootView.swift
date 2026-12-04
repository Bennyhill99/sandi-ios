import SwiftUI

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var emergency: EmergencyCoordinator
    @EnvironmentObject private var pins: PINStore
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            if settings.hasOnboarded && !pins.hasPIN {
                // Set up before PINs existed: ask for one before going on.
                CreatePINPrompt()
            } else if settings.hasOnboarded {
                HomeView()
            } else {
                OnboardingView()
            }
        }
        .fullScreenCover(isPresented: Binding(get: { emergency.active != nil }, set: { _ in })) {
            EmergencyView()
                .interactiveDismissDisabled()
        }
        .background {
            if settings.selfieRemoteEnabled {
                HiddenVolumeSlider(listener: model.selfieRemote).frame(width: 1, height: 1)
            }
        }
        .onChange(of: scenePhase, initial: true) { updateRemote() }
        .onChange(of: emergency.active == nil) { updateRemote() }
        .onChange(of: settings.selfieRemoteEnabled) { updateRemote() }
        .onChange(of: settings.hasOnboarded) { updateRemote() }
        .tint(.sandiMint)
        .preferredColorScheme(.dark)
    }

    private func updateRemote() {
        model.updateSelfieRemote(appActive: scenePhase == .active)
    }
}
