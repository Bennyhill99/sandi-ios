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
        .tint(.sandiRed)
    }
}

extension Color {
    static let sandiRed = Color(red: 0.85, green: 0.11, blue: 0.18)
}
