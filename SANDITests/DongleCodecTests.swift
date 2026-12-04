import XCTest
@testable import SANDI

final class DongleCodecTests: XCTestCase {
    private let codec = DongleCodec(key: SANDIBluetooth.demoKey)

    func testRoundTrip() throws {
        let message = DongleMessage(type: .panic, counter: 123_456, battery: 87, flags: 2)
        let data = codec.encode(message)
        XCTAssertEqual(data.count, 16)
        XCTAssertEqual(try codec.decode(data), message)
    }

    func testMatchesPublishedExample() throws {
        // Same vector as docs/dongle-protocol.md, so dongle firmware can be checked against it.
        let message = DongleMessage(type: .panic, counter: 1, battery: 100)
        XCTAssertEqual(codec.encode(message).hexString, DongleProtocolVectors.panicCounter1)
    }

    func testRejectsTamperedMessage() {
        var data = codec.encode(DongleMessage(type: .test, counter: 5, battery: 50))
        data[1] = DongleMessageType.panic.rawValue
        XCTAssertThrowsError(try codec.decode(data)) { XCTAssertEqual($0 as? DongleCodecError, .badSignature) }
    }

    func testRejectsWrongLength() {
        XCTAssertThrowsError(try codec.decode(Data([1, 2, 3]))) {
            XCTAssertEqual($0 as? DongleCodecError, .wrongLength)
        }
    }

    func testReplayGuard() {
        let defaults = UserDefaults(suiteName: "sandi.tests.\(UUID())")!
        let guardian = ReplayGuard(defaults: defaults)
        XCTAssertTrue(guardian.accept(10))
        XCTAssertFalse(guardian.accept(10))
        XCTAssertFalse(guardian.accept(9))
        XCTAssertTrue(guardian.accept(11))
    }
}

enum DongleProtocolVectors {
    static let panicCounter1 = "0101000000016400daa19c0b7c17b13d"
}

final class SelfieRemoteTests: XCTestCase {
    @MainActor
    func testPressCountsMapToMessages() {
        XCTAssertNil(SelfieRemoteListener.messageType(forPresses: 0))
        XCTAssertEqual(SelfieRemoteListener.messageType(forPresses: 1), .test)
        XCTAssertEqual(SelfieRemoteListener.messageType(forPresses: 2), .panic)
        XCTAssertEqual(SelfieRemoteListener.messageType(forPresses: 5), .panic)
    }
}
