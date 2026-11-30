import XCTest
@testable import SANDI

final class PINStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var clock = Date(timeIntervalSince1970: 1_000_000)
    private var store: PINStore!

    override func setUp() {
        defaults = UserDefaults(suiteName: "PINStoreTests")!
        defaults.removePersistentDomain(forName: "PINStoreTests")
        store = PINStore(service: "com.sandisafety.pin.tests", defaults: defaults, now: { [unowned self] in clock })
        store.removePIN()
    }

    override func tearDown() {
        store.removePIN()
    }

    func testValidation() {
        XCTAssertTrue(PINStore.isValid("482915"))
        XCTAssertFalse(PINStore.isValid("48291"))
        XCTAssertFalse(PINStore.isValid("48291a"))
        XCTAssertTrue(PINStore.isTooSimple("111111"))
        XCTAssertTrue(PINStore.isTooSimple("123456"))
        XCTAssertTrue(PINStore.isTooSimple("987654"))
        XCTAssertFalse(PINStore.isTooSimple("482915"))
    }

    func testSetAndVerify() throws {
        XCTAssertFalse(store.hasPIN)
        try store.setPIN("482915")
        XCTAssertTrue(store.hasPIN)
        XCTAssertEqual(store.verify("482915"), .correct)
        XCTAssertEqual(store.verify("000000"), .wrong(attemptsLeft: 4))
        // A fresh store reads the same Keychain item.
        let again = PINStore(service: "com.sandisafety.pin.tests", defaults: defaults)
        XCTAssertTrue(again.hasPIN)
        XCTAssertTrue(again.matches("482915"))
    }

    func testLockoutAfterFiveWrongGuesses() throws {
        try store.setPIN("482915")
        for left in stride(from: 4, through: 1, by: -1) {
            XCTAssertEqual(store.verify("000000"), .wrong(attemptsLeft: left))
        }
        XCTAssertEqual(store.verify("000000"), .locked(until: clock.addingTimeInterval(30)))
        // Even the right PIN is refused while locked.
        XCTAssertEqual(store.verify("482915"), .locked(until: clock.addingTimeInterval(30)))
        clock += 31
        XCTAssertEqual(store.verify("000000"), .locked(until: clock.addingTimeInterval(60)))
        clock += 61
        XCTAssertEqual(store.verify("482915"), .correct)
        XCTAssertEqual(store.verify("000000"), .wrong(attemptsLeft: 4))
    }
}
