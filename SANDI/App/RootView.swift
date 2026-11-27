import SwiftUI

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var emergency: EmergencyCoordinator

    var body: some View {
        Group {
            if settings.hasOnboarded {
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
