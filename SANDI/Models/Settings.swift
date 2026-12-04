import Foundation

struct EmergencyContact: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    /// E.164 format, e.g. +447700900123
    var phone: String

    /// Strips formatting and converts UK numbers like 07700 900123 to +447700900123.
    static func normalise(_ raw: String) -> String {
        var digits = raw.filter { $0.isNumber || $0 == "+" }
        if digits.hasPrefix("07") { digits = "+44" + digits.dropFirst() }
        if digits.hasPrefix("00") { digits = "+" + digits.dropFirst(2) }
        return digits
    }
}

/// User settings, persisted in UserDefaults.
final class AppSettings: ObservableObject {
    private let defaults: UserDefaults

    @Published var hasOnboarded: Bool { didSet { defaults.set(hasOnboarded, forKey: Keys.onboarded) } }
    @Published var userName: String { didSet { defaults.set(userName, forKey: Keys.userName) } }
    @Published var contacts: [EmergencyContact] { didSet { save(contacts, Keys.contacts) } }
    @Published var recordingEnabled: Bool { didSet { defaults.set(recordingEnabled, forKey: Keys.recording) } }
    /// Base URL of the SANDI alert server. Empty = demo mode (alerts are logged, not sent).
    @Published var serverURL: String { didSet { defaults.set(serverURL, forKey: Keys.server) } }
    /// Demo: a Bluetooth selfie remote triggers SANDI while the app is open.
    @Published var selfieRemoteEnabled: Bool { didSet { defaults.set(selfieRemoteEnabled, forKey: Keys.selfieRemote) } }

    // What a charm press activates (the "Now let's get you set up" screen).
    @Published var sirenEnabled: Bool { didSet { defaults.set(sirenEnabled, forKey: Keys.siren) } }
    @Published var lockEnabled: Bool { didSet { defaults.set(lockEnabled, forKey: Keys.lock) } }
    @Published var messageContactsEnabled: Bool { didSet { defaults.set(messageContactsEnabled, forKey: Keys.message) } }
    @Published var shareLocationEnabled: Bool { didSet { defaults.set(shareLocationEnabled, forKey: Keys.location) } }

    private enum Keys {
        static let onboarded = "sandi.onboarded"
        static let userName = "sandi.userName"
        static let contacts = "sandi.contacts"
        static let recording = "sandi.recordingEnabled"
        static let server = "sandi.serverURL"
        static let selfieRemote = "sandi.selfieRemoteEnabled"
        static let siren = "sandi.sirenEnabled"
        static let lock = "sandi.lockEnabled"
        static let message = "sandi.messageContactsEnabled"
        static let location = "sandi.shareLocationEnabled"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasOnboarded = defaults.bool(forKey: Keys.onboarded)
        userName = defaults.string(forKey: Keys.userName) ?? ""
        recordingEnabled = defaults.bool(forKey: Keys.recording)
        serverURL = defaults.string(forKey: Keys.server) ?? ""
        selfieRemoteEnabled = defaults.bool(forKey: Keys.selfieRemote)
        sirenEnabled = defaults.object(forKey: Keys.siren) as? Bool ?? true
        lockEnabled = defaults.object(forKey: Keys.lock) as? Bool ?? true
        messageContactsEnabled = defaults.object(forKey: Keys.message) as? Bool ?? true
        shareLocationEnabled = defaults.object(forKey: Keys.location) as? Bool ?? true
        contacts = (defaults.data(forKey: Keys.contacts))
            .flatMap { try? JSONDecoder().decode([EmergencyContact].self, from: $0) } ?? []
    }

    /// Puts every setting back to how a new install starts (for testing setup again).
    /// Clears every "sandi." key, which includes the linked charm and chosen apps.
    func resetAll() {
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("sandi.") {
            defaults.removeObject(forKey: key)
        }
        userName = ""
        contacts = []
        recordingEnabled = false
        serverURL = ""
        selfieRemoteEnabled = false
        sirenEnabled = true
        lockEnabled = true
        messageContactsEnabled = true
        shareLocationEnabled = true
        hasOnboarded = false
    }

    private func save<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
