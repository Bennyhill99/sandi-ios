import CryptoKit
import Foundation
import Security

/// The SANDI app PIN, needed (after Face ID) to end an emergency.
/// It is separate from the phone's passcode. Only a salted hash is kept, in the Keychain,
/// on this device only. Wrong guesses lock entry for a while, longer each time.
final class PINStore: ObservableObject {
    static let length = 6
    /// Wrong guesses allowed before entry is locked.
    static let freeAttempts = 5

    @Published private(set) var hasPIN: Bool

    private let service: String
    private let defaults: UserDefaults
    private let now: () -> Date

    private enum Keys {
        static let account = "app-pin"
        static let failures = "sandi.pin.failures"
        static let lockedUntil = "sandi.pin.lockedUntil"
    }

    enum Result: Equatable {
        case correct
        case wrong(attemptsLeft: Int)
        case locked(until: Date)
    }

    init(service: String = "com.sandisafety.pin", defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.service = service
        self.defaults = defaults
        self.now = now
        hasPIN = false
        hasPIN = readItem() != nil
    }

    static func isValid(_ pin: String) -> Bool {
        pin.count == length && pin.allSatisfy(\.isASCII) && pin.allSatisfy(\.isNumber)
    }

    /// Weak PINs that are easy to guess (all the same digit, or a straight run).
    static func isTooSimple(_ pin: String) -> Bool {
        let digits = pin.compactMap(\.wholeNumberValue)
        guard digits.count == pin.count, digits.count > 1 else { return true }
        if Set(digits).count == 1 { return true }
        let steps = Set(zip(digits, digits.dropFirst()).map { $1 - $0 })
        return steps == [1] || steps == [-1]
    }

    func setPIN(_ pin: String) throws {
        guard Self.isValid(pin) else { throw PINError.invalid }
        var salt = Data(count: 16)
        _ = salt.withUnsafeMutableBytes { SecRandomCopyBytes(kSecRandomDefault, 16, $0.baseAddress!) }
        let stored = salt + Self.hash(pin, salt: salt)
        try writeItem(stored)
        resetFailures()
        hasPIN = true
    }

    /// Checks a PIN without counting it as an attempt (used by tests).
    func matches(_ pin: String) -> Bool {
        guard let stored = readItem(), stored.count > 16 else { return false }
        let salt = stored.prefix(16)
        return Self.hash(pin, salt: Data(salt)) == stored.dropFirst(16)
    }

    /// Checks a PIN typed by the user, applying the wrong-guess lockout.
    func verify(_ pin: String) -> Result {
        if let until = lockedUntil, until > now() { return .locked(until: until) }
        if matches(pin) {
            resetFailures()
            return .correct
        }
        let failures = defaults.integer(forKey: Keys.failures) + 1
        defaults.set(failures, forKey: Keys.failures)
        if failures >= Self.freeAttempts {
            // 30s after the 5th wrong guess, then 1, 2, 4… minutes, capped at an hour.
            let extra = failures - Self.freeAttempts
            let seconds = min(30 * pow(2, Double(extra)), 3600)
            let until = now().addingTimeInterval(seconds)
            defaults.set(until, forKey: Keys.lockedUntil)
            return .locked(until: until)
        }
        return .wrong(attemptsLeft: Self.freeAttempts - failures)
    }

    var lockedUntil: Date? { defaults.object(forKey: Keys.lockedUntil) as? Date }

    func removePIN() {
        SecItemDelete(baseQuery as CFDictionary)
        resetFailures()
        hasPIN = false
    }

    private func resetFailures() {
        defaults.removeObject(forKey: Keys.failures)
        defaults.removeObject(forKey: Keys.lockedUntil)
    }

    private static func hash(_ pin: String, salt: Data) -> Data {
        Data(SHA256.hash(data: salt + Data(pin.utf8)))
    }

    // MARK: Keychain

    private var baseQuery: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: Keys.account]
    }

    private func readItem() -> Data? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    private func writeItem(_ data: Data) throws {
        SecItemDelete(baseQuery as CFDictionary)
        var item = baseQuery
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else { throw PINError.keychain(status) }
    }

    enum PINError: Error {
        case invalid
        case keychain(OSStatus)
    }
}
