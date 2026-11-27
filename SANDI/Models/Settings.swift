import Foundation

struct EmergencyContact: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    /// E.164 format, e.g. +447700900123
    var phone: String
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

    private enum Keys {
        static let onboarded = "sandi.onboarded"
        static let userName = "sandi.userName"
        static let contacts = "sandi.contacts"
        static let recording = "sandi.recordingEnabled"
        static let server = "sandi.serverURL"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasOnboarded = defaults.bool(forKey: Keys.onboarded)
        userName = defaults.string(forKey: Keys.userName) ?? ""
        recordingEnabled = defaults.bool(forKey: Keys.recording)
        serverURL = defaults.string(forKey: Keys.server) ?? ""
        contacts = (defaults.data(forKey: Keys.contacts))
            .flatMap { try? JSONDecoder().decode([EmergencyContact].self, from: $0) } ?? []
    }

    private func save<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
