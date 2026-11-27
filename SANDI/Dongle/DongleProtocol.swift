import CoreBluetooth
import CryptoKit
import Foundation

/// Bluetooth identifiers for the SANDI dongle. See docs/dongle-protocol.md.
enum SANDIBluetooth {
    static let service = CBUUID(string: "07B32F54-0CC8-4B01-8CD6-C836E9AD7144")
    /// Dongle -> phone, notify. Carries a 16-byte `DongleMessage`.
    static let alertCharacteristic = CBUUID(string: "76E3DB33-582B-417F-971A-CF7AEA62489D")
    /// Phone -> dongle, write. Acknowledgements.
    static let controlCharacteristic = CBUUID(string: "50B7F9B9-FCD6-4664-AE61-E1BF949BB2CC")

    /// DEMO ONLY: a fixed shared key used by the app and the simulators.
    /// Real dongles will agree a per-device key at pairing.
    static let demoKey = SymmetricKey(data: Data(hexString: "4b27c611b5a59dc9139523b08bdc692d56bf85b5a82ade2da41bc396bf627fb4")!)
}

enum DongleMessageType: UInt8, CaseIterable {
    case panic = 0x01
    case cancel = 0x02
    case heartbeat = 0x03
    case test = 0x04
}

/// One message from the dongle. Wire format (16 bytes):
/// [0] version, [1] type, [2..5] counter (big-endian), [6] battery %, [7] flags,
/// [8..15] first 8 bytes of HMAC-SHA256(key, bytes 0..7).
struct DongleMessage: Equatable {
    static let length = 16
    static let currentVersion: UInt8 = 1

    var version: UInt8 = DongleMessage.currentVersion
    var type: DongleMessageType
    var counter: UInt32
    var battery: UInt8
    var flags: UInt8 = 0
}

enum DongleCodecError: Error, Equatable {
    case wrongLength
    case badSignature
    case unsupportedVersion
    case unknownType
}

struct DongleCodec {
    let key: SymmetricKey

    func encode(_ message: DongleMessage) -> Data {
        var body = Data([message.version, message.type.rawValue])
        withUnsafeBytes(of: message.counter.bigEndian) { body.append(contentsOf: $0) }
        body.append(message.battery)
        body.append(message.flags)
        return body + signature(for: body)
    }

    func decode(_ data: Data) throws -> DongleMessage {
        guard data.count == DongleMessage.length else { throw DongleCodecError.wrongLength }
        let bytes = [UInt8](data)
        let body = Data(bytes[0..<8])
        let received = Data(bytes[8..<16])
        guard Self.constantTimeEqual(signature(for: body), received) else { throw DongleCodecError.badSignature }
        guard bytes[0] == DongleMessage.currentVersion else { throw DongleCodecError.unsupportedVersion }
        guard let type = DongleMessageType(rawValue: bytes[1]) else { throw DongleCodecError.unknownType }
        let counter = UInt32(bytes[2]) << 24 | UInt32(bytes[3]) << 16 | UInt32(bytes[4]) << 8 | UInt32(bytes[5])
        return DongleMessage(version: bytes[0], type: type, counter: counter, battery: bytes[6], flags: bytes[7])
    }

    func signature(for body: Data) -> Data {
        Data(HMAC<SHA256>.authenticationCode(for: body, using: key)).prefix(8)
    }

    private static func constantTimeEqual(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for (x, y) in zip(a, b) { diff |= x ^ y }
        return diff == 0
    }
}

/// Rejects replayed messages: each accepted counter must be higher than the last one.
final class ReplayGuard {
    private let defaults: UserDefaults
    private let storageKey: String

    init(defaults: UserDefaults = .standard, storageKey: String = "sandi.lastDongleCounter") {
        self.defaults = defaults
        self.storageKey = storageKey
    }

    var lastCounter: UInt32 {
        UInt32(truncatingIfNeeded: defaults.integer(forKey: storageKey))
    }

    /// Returns true and records the counter if it is new.
    func accept(_ counter: UInt32) -> Bool {
        let hasValue = defaults.object(forKey: storageKey) != nil
        guard !hasValue || counter > lastCounter else { return false }
        defaults.set(Int(counter), forKey: storageKey)
        return true
    }

    func reset() { defaults.removeObject(forKey: storageKey) }
}

extension Data {
    init?(hexString: String) {
        let chars = Array(hexString)
        guard chars.count % 2 == 0 else { return nil }
        var data = Data(capacity: chars.count / 2)
        var i = 0
        while i < chars.count {
            guard let byte = UInt8(String(chars[i...i + 1]), radix: 16) else { return nil }
            data.append(byte)
            i += 2
        }
        self = data
    }

    var hexString: String { map { String(format: "%02x", $0) }.joined() }
}
