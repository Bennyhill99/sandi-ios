import CoreBluetooth
import Foundation

/// Connects to the SANDI dongle over Bluetooth LE and turns its notifications
/// into verified `DongleMessage`s. Uses state restoration so iOS can relaunch
/// SANDI in the background when the dongle sends a message.
final class DongleManager: NSObject, ObservableObject {
    enum Status: Equatable {
        case bluetoothOff
        case unauthorized
        case notPaired
        case searching
        case connecting
        case connected
        case disconnected
    }

    @Published private(set) var status: Status = .notPaired
    @Published private(set) var battery: Int?
    @Published private(set) var lastHeard: Date?
    @Published private(set) var lastError: String?

    /// Called on the main queue for every verified, non-replayed message.
    var onMessage: ((DongleMessage) -> Void)?

    private static let restoreID = "com.sandisafety.central"
    private static let pairedKey = "sandi.pairedDongleID"

    private let codec = DongleCodec(key: SANDIBluetooth.demoKey)
    private let replayGuard = ReplayGuard()
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var controlCharacteristic: CBCharacteristic?
    private var wantsPairing = false

    private var pairedID: UUID? {
        get { UserDefaults.standard.string(forKey: Self.pairedKey).flatMap(UUID.init) }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: Self.pairedKey) }
    }

    var isPaired: Bool { pairedID != nil }

    override init() {
        super.init()
        central = CBCentralManager(
            delegate: self,
            queue: .main,
            options: [CBCentralManagerOptionRestoreIdentifierKey: Self.restoreID]
        )
    }

    /// Scan for a nearby SANDI dongle (or simulator) and remember the first one found.
    func startPairing() {
        wantsPairing = true
        replayGuard.reset()
        guard central.state == .poweredOn else { return }
        status = .searching
        central.scanForPeripherals(withServices: [SANDIBluetooth.service])
    }

    /// Stop looking for a new dongle (e.g. nothing was found in time).
    func cancelPairing() {
        wantsPairing = false
        guard pairedID == nil, status == .searching else { return }
        central.stopScan()
        status = .notPaired
    }

    /// Shows iOS's own "Turn on Bluetooth" alert, which has a Settings button.
    /// Apps aren't allowed to open the Bluetooth settings page directly.
    func promptToTurnOnBluetooth() {
        powerPrompt = CBCentralManager(delegate: nil, queue: .main,
                                       options: [CBCentralManagerOptionShowPowerAlertKey: true])
    }
    private var powerPrompt: CBCentralManager?

    func forget() {
        if let peripheral { central.cancelPeripheralConnection(peripheral) }
        peripheral = nil
        pairedID = nil
        replayGuard.reset()
        status = .notPaired
    }

    /// Entry point for every incoming payload, from Bluetooth or the in-app simulator.
    func handleIncoming(_ data: Data) {
        do {
            let message = try codec.decode(data)
            guard replayGuard.accept(message.counter) else {
                lastError = "Ignored a replayed message"
                return
            }
            lastHeard = Date()
            battery = Int(message.battery)
            lastError = nil
            acknowledge(message)
            onMessage?(message)
        } catch {
            lastError = "Ignored an invalid message (\(error))"
        }
    }

    private func acknowledge(_ message: DongleMessage) {
        guard let peripheral, let controlCharacteristic else { return }
        var ack = Data([0xA1, message.type.rawValue])
        withUnsafeBytes(of: message.counter.bigEndian) { ack.append(contentsOf: $0) }
        peripheral.writeValue(ack, for: controlCharacteristic, type: .withResponse)
    }

    private func connect(_ p: CBPeripheral) {
        peripheral = p
        p.delegate = self
        status = .connecting
        // A pending connect never times out, so iOS reconnects whenever the dongle comes back into range.
        central.connect(p)
    }

    private func reconnectToPaired() {
        guard let id = pairedID else {
            status = .notPaired
            if wantsPairing { startPairing() }
            return
        }
        if let p = central.retrievePeripherals(withIdentifiers: [id]).first {
            connect(p)
        } else {
            status = .searching
            central.scanForPeripherals(withServices: [SANDIBluetooth.service])
        }
    }
}

extension DongleManager: CBCentralManagerDelegate {
    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        if let restored = (dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral])?.first {
            peripheral = restored
            restored.delegate = self
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if let peripheral, peripheral.state == .connected {
                status = .connected
                peripheral.discoverServices([SANDIBluetooth.service])
            } else {
                reconnectToPaired()
            }
        case .unauthorized:
            status = .unauthorized
        default:
            status = .bluetoothOff
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        if let id = pairedID, peripheral.identifier != id { return }
        central.stopScan()
        wantsPairing = false
        pairedID = peripheral.identifier
        connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        status = .connected
        peripheral.discoverServices([SANDIBluetooth.service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        status = .disconnected
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        status = .disconnected
        controlCharacteristic = nil
        if pairedID == peripheral.identifier { central.connect(peripheral) }
    }
}

extension DongleManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == SANDIBluetooth.service }) else { return }
        peripheral.discoverCharacteristics(
            [SANDIBluetooth.alertCharacteristic, SANDIBluetooth.controlCharacteristic], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        for characteristic in service.characteristics ?? [] {
            switch characteristic.uuid {
            case SANDIBluetooth.alertCharacteristic:
                peripheral.setNotifyValue(true, for: characteristic)
            case SANDIBluetooth.controlCharacteristic:
                controlCharacteristic = characteristic
            default:
                break
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard characteristic.uuid == SANDIBluetooth.alertCharacteristic, let data = characteristic.value else { return }
        handleIncoming(data)
    }
}

/// In-app stand-in for the dongle. Builds real signed messages and feeds them
/// through the same path as Bluetooth, so the codec and replay checks are exercised.
struct InAppDongleSimulator {
    let manager: DongleManager
    let codec = DongleCodec(key: SANDIBluetooth.demoKey)

    func send(_ type: DongleMessageType, battery: UInt8 = 87) {
        // Seconds since 2024 keeps the counter rising across launches; +1 covers quick repeats.
        let clock = UInt32(Date().timeIntervalSince1970 - 1_704_067_200)
        let counter = max(clock, ReplayGuard().lastCounter &+ 1)
        let message = DongleMessage(type: type, counter: counter, battery: battery)
        manager.handleIncoming(codec.encode(message))
    }
}
