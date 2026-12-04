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
                .environmentObject(model.selfieRemote)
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
    let selfieRemote = SelfieRemoteListener()
    let emergency: EmergencyCoordinator

    init() {
        emergency = EmergencyCoordinator(settings: settings, pins: pins, blocker: blocker, location: location)
        dongle.onMessage = { [weak self] message in
            Task { @MainActor in self?.emergency.handle(message) }
        }
        selfieRemote.onPresses = { [weak self] count in
            guard let self else { return }
            if self.emergency.active != nil {
                // During an alert, a double click (the gesture that started it) cancels it.
                // The coordinator ignores cancels in the first few seconds.
                if count >= 2 { self.simulator.send(.cancel) }
                return
            }
            guard let type = SelfieRemoteListener.messageType(forPresses: count) else { return }
            // Same path as the simulator: a signed message through the dongle checks.
            self.simulator.send(type)
        }
    }

    /// Listen to the selfie remote only while SANDI is open and set up. During an alert it
    /// keeps listening, so a double click can cancel the alert.
    func updateSelfieRemote(appActive: Bool) {
        if let active = emergency.active {
            if settings.selfieRemoteEnabled && appActive {
                selfieRemote.start(duringAlarm: true)
            } else {
                selfieRemote.stop(active.alarmOn ? .alarm : .keepVolume)
            }
        } else if settings.selfieRemoteEnabled && settings.hasOnboarded && appActive {
            selfieRemote.start()
        } else {
            selfieRemote.stop(.restoreVolume)
        }
    }

    var simulator: InAppDongleSimulator { InAppDongleSimulator(manager: dongle) }
}
