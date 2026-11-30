import SwiftUI

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var emergency: EmergencyCoordinator
    @EnvironmentObject private var pins: PINStore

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
        .tint(.sandiMint)
        .preferredColorScheme(.dark)
    }
}
