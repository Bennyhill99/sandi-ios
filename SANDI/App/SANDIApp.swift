import SwiftUI

@main
struct SANDIApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
                .environmentObject(model.settings)
                .environmentObject(model.pins)
                .environmentObject(model.dongle)
                .environmentObject(model.blocker)
                .environmentObject(model.emergency)
                .environmentObject(model.location)
        }
    }
}

/// Owns the long-lived services and wires the dongle to the emergency flow.
@MainActor
final class AppModel: ObservableObject {
    let settings = AppSettings()
    let pins = PINStore()
    let dongle = DongleManager()
    let blocker = AppBlocker()
    let location = LocationService()
    let emergency: EmergencyCoordinator

    init() {
        emergency = EmergencyCoordinator(settings: settings, pins: pins, blocker: blocker, location: location)
        dongle.onMessage = { [weak self] message in
            Task { @MainActor in self?.emergency.handle(message) }
        }
    }

    var simulator: InAppDongleSimulator { InAppDongleSimulator(manager: dongle) }
}
