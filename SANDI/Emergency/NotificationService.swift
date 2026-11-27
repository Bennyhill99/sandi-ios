import UserNotifications

/// Local notifications. The emergency notification uses a critical alert sound,
/// which plays even on silent once Apple grants the Critical Alerts entitlement.
/// Until then iOS plays it as a normal notification sound.
enum NotificationService {
    static func requestPermission() async -> Bool {
        let options: UNAuthorizationOptions = [.alert, .sound, .badge, .criticalAlert]
        return (try? await UNUserNotificationCenter.current().requestAuthorization(options: options)) ?? false
    }

    static func postEmergency(test: Bool, loud: Bool = true) {
        let content = UNMutableNotificationContent()
        content.title = test ? "SANDI test alert" : "SANDI emergency"
        content.body = test
            ? "Your dongle works. No one was contacted."
            : "Your emergency contacts are being alerted. Open SANDI to see status or mark yourself safe."
        if loud {
            content.sound = .criticalSoundNamed(UNNotificationSoundName("alarm.wav"), withAudioVolume: 1.0)
            content.interruptionLevel = .critical
        } else {
            content.interruptionLevel = .timeSensitive
        }
        let request = UNNotificationRequest(identifier: "sandi.emergency", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    static func postInfo(_ title: String, _ body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    static func clearEmergency() {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["sandi.emergency"])
    }
}
