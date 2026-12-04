import CoreLocation
import Foundation
import LocalAuthentication
import UIKit

/// Runs the emergency sequence when the dongle (or simulator) sends a panic:
/// alarm, alert contacts with live location, block chosen apps, optional recording,
/// and the SANDI lock screen. Only the owner, on the phone, can end it.
@MainActor
final class EmergencyCoordinator: ObservableObject {
    struct ActiveEmergency: Equatable {
        var startedAt = Date()
        var isTest: Bool
        var alertId: String?
        var trackingUrl: String?
        var deliveries: [AlertAPI.Delivery] = []
        var sendError: String?
        var alarmOn = true
        var recordingURL: URL?
    }

    @Published private(set) var active: ActiveEmergency?
    @Published private(set) var lastSafeReport: [AlertAPI.Delivery] = []
    /// Face ID passed; the SANDI PIN is needed next to end the emergency.
    @Published private(set) var awaitingPIN = false

    private let settings: AppSettings
    private let pins: PINStore
    private let blocker: AppBlocker
    private let location: LocationService
    private let audio = AudioController()
    private var lastLocationSent = Date.distantPast
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    init(settings: AppSettings, pins: PINStore, blocker: AppBlocker, location: LocationService) {
        self.settings = settings
        self.pins = pins
        self.blocker = blocker
        self.location = location
        location.onUpdate = { [weak self] loc in
            Task { @MainActor in self?.locationChanged(loc) }
        }
    }

    func handle(_ message: DongleMessage) {
        switch message.type {
        case .panic: trigger(test: false)
        case .test: trigger(test: true)
        case .cancel:
            // Cancel uses the same gesture that raised the alert (a double click on the demo
            // clicker) and ends the alert completely, as Andy chose on 2026-12-04.
            // With no alert running, treat it as a call for help: someone in danger may press
            // several times, and must never get nothing.
            guard let current = active else { trigger(test: false); return }
            // Presses in the first few seconds are the panic that started it, not a cancel.
            guard Date().timeIntervalSince(current.startedAt) > Self.cancelGrace else { return }
            Task { await endEmergency() }
        case .heartbeat: break
        }
    }

    func trigger(test: Bool) {
        guard active == nil else { return }
        beginBackgroundTime()
        active = ActiveEmergency(isTest: test)
        awaitingPIN = false

        if settings.sirenEnabled {
            audio.startAlarm(recording: settings.recordingEnabled && !test)
        } else {
            active?.alarmOn = false
        }
        NotificationService.postEmergency(test: test, loud: settings.sirenEnabled)

        guard !test else { return }
        if settings.shareLocationEnabled { location.start() }
        if settings.lockEnabled { blocker.block() }
        if settings.recordingEnabled {
            active?.recordingURL = audio.startRecording()
        }
        if settings.messageContactsEnabled { Task { await sendAlert() } }
    }

    /// Charm presses this soon after an alert starts can't cancel it.
    static let cancelGrace: TimeInterval = 5

    func silenceAlarm() {
        audio.stopAlarm()
        active?.alarmOn = false
    }

    /// Step 1 of ending an emergency: Face ID, or the iPhone passcode if Face ID fails or isn't available.
    /// Then the SANDI PIN is asked for. Without a PIN set up, Face ID alone ends it.
    func markSafe() async {
        guard active != nil, !awaitingPIN else { return }
        guard await authenticateOwner() else { return }
        if pins.hasPIN {
            awaitingPIN = true
        } else {
            await endEmergency()
        }
    }

    /// Step 2: the SANDI PIN. Ends the emergency when it's right.
    func submitPIN(_ pin: String) async -> PINStore.Result {
        guard active != nil, awaitingPIN else { return .wrong(attemptsLeft: 0) }
        let result = pins.verify(pin)
        if result == .correct { await endEmergency() }
        return result
    }

    /// Back out of the PIN step (Face ID will be asked again next time).
    func cancelPIN() {
        awaitingPIN = false
    }

    private func endEmergency() async {
        guard let current = active else { return }
        awaitingPIN = false
        audio.stopAlarm()
        audio.stopRecording()
        location.stop()
        blocker.unblock()
        NotificationService.clearEmergency()

        if !current.isTest, let alertId = current.alertId {
            let api = AlertAPI(serverURL: settings.serverURL)
            lastSafeReport = (try? await api.markSafe(alertId: alertId, contacts: settings.contacts))?.deliveries ?? []
        }
        active = nil
        endBackgroundTime()
    }

    /// Re-try sending the alert, e.g. after the phone regains signal.
    func retrySend() {
        guard let current = active, !current.isTest, current.alertId == nil,
              settings.messageContactsEnabled else { return }
        Task { await sendAlert() }
    }

    private func sendAlert() async {
        let api = AlertAPI(serverURL: settings.serverURL)
        do {
            let response = try await api.raiseAlert(
                name: settings.userName.isEmpty ? "A SANDI user" : settings.userName,
                contacts: settings.contacts,
                location: settings.shareLocationEnabled ? location.latest : nil,
                test: false)
            active?.alertId = response.alertId
            active?.trackingUrl = response.trackingUrl
            active?.deliveries = response.deliveries
            active?.sendError = nil
        } catch {
            active?.sendError = "Couldn't reach the SANDI server. Retrying…"
            try? await Task.sleep(for: .seconds(10))
            if active != nil, active?.alertId == nil { await sendAlert() }
        }
    }

    private func locationChanged(_ loc: CLLocation) {
        guard settings.shareLocationEnabled, let alertId = active?.alertId, Date().timeIntervalSince(lastLocationSent) > 20 else { return }
        lastLocationSent = Date()
        let api = AlertAPI(serverURL: settings.serverURL)
        Task { try? await api.updateLocation(alertId: alertId, location: loc) }
    }

    private func authenticateOwner() async -> Bool {
        let context = LAContext()
        // If Face ID doesn't recognise the user, iOS offers this button to type the iPhone passcode.
        context.localizedFallbackTitle = "Enter iPhone Passcode"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return true }
        return (try? await context.evaluatePolicy(
            .deviceOwnerAuthentication,
            localizedReason: "Use Face ID or your iPhone passcode to end the alert")) ?? false
    }

    private func beginBackgroundTime() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "SANDI emergency") { [weak self] in
            Task { @MainActor in self?.endBackgroundTime() }
        }
    }

    private func endBackgroundTime() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }
}
