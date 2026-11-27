#!/usr/bin/env swift
// SANDI dongle simulator for macOS.
// Pretends to be a SANDI dongle over Bluetooth LE so the iPhone app can pair
// with it and receive real, signed messages.
//
// Run:   swift tools/sandi-dongle-sim.swift
// Keys:  p = panic, c = cancel, t = test press, h = heartbeat, q = quit
// macOS will ask to allow Terminal to use Bluetooth the first time.

import CoreBluetooth
import CryptoKit
import Foundation

let serviceUUID = CBUUID(string: "07B32F54-0CC8-4B01-8CD6-C836E9AD7144")
let alertUUID = CBUUID(string: "76E3DB33-582B-417F-971A-CF7AEA62489D")
let controlUUID = CBUUID(string: "50B7F9B9-FCD6-4664-AE61-E1BF949BB2CC")
// DEMO ONLY shared key, same as SANDIBluetooth.demoKey in the app.
let keyHex = "4b27c611b5a59dc9139523b08bdc692d56bf85b5a82ade2da41bc396bf627fb4"

func hexToData(_ hex: String) -> Data {
    var data = Data()
    var index = hex.startIndex
    while index < hex.endIndex {
        let next = hex.index(index, offsetBy: 2)
        data.append(UInt8(hex[index..<next], radix: 16)!)
        index = next
    }
    return data
}

let key = SymmetricKey(data: hexToData(keyHex))

final class Dongle: NSObject, CBPeripheralManagerDelegate {
    private var manager: CBPeripheralManager!
    private var alert: CBMutableCharacteristic!
    private var counter = UInt32(Date().timeIntervalSince1970 - 1_704_067_200)
    private var battery: UInt8 = 92
    private var subscribed = false

    override init() {
        super.init()
        manager = CBPeripheralManager(delegate: self, queue: .main)
    }

    func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        guard peripheral.state == .poweredOn else {
            print("Bluetooth not ready (state \(peripheral.state.rawValue)). Check Bluetooth is on and Terminal is allowed.")
            return
        }
        alert = CBMutableCharacteristic(type: alertUUID, properties: [.notify, .read], value: nil, permissions: [.readable])
        let control = CBMutableCharacteristic(type: controlUUID, properties: [.write], value: nil, permissions: [.writeable])
        let service = CBMutableService(type: serviceUUID, primary: true)
        service.characteristics = [alert, control]
        peripheral.add(service)
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error { print("Could not add service: \(error)"); return }
        peripheral.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [serviceUUID],
            CBAdvertisementDataLocalNameKey: "SANDI-SIM",
        ])
        print("Advertising as SANDI-SIM. In the app tap \"Pair dongle\".")
        print("Keys: p = panic, c = cancel, t = test press, h = heartbeat, q = quit")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didSubscribeTo characteristic: CBCharacteristic) {
        subscribed = true
        print("Phone connected and listening.")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, central: CBCentral, didUnsubscribeFrom characteristic: CBCharacteristic) {
        subscribed = false
        print("Phone disconnected.")
    }

    func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        for request in requests {
            if let value = request.value { print("Phone acknowledged: \(value.map { String(format: "%02x", $0) }.joined())") }
            peripheral.respond(to: request, withResult: .success)
        }
    }

    func send(type: UInt8, name: String) {
        counter += 1
        if battery > 5 { battery -= 1 }
        var body = Data([1, type])
        withUnsafeBytes(of: counter.bigEndian) { body.append(contentsOf: $0) }
        body.append(battery)
        body.append(0)
        let tag = Data(HMAC<SHA256>.authenticationCode(for: body, using: key)).prefix(8)
        let message = body + tag
        let sent = manager.updateValue(message, for: alert, onSubscribedCentrals: nil)
        let hex = message.map { String(format: "%02x", $0) }.joined()
        print(subscribed
              ? "Sent \(name) \(hex)\(sent ? "" : " (queued)")"
              : "No phone connected yet; \(name) not delivered.")
    }
}

let dongle = Dongle()

Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in dongle.send(type: 3, name: "heartbeat") }

FileHandle.standardInput.readabilityHandler = { handle in
    guard let line = String(data: handle.availableData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
    DispatchQueue.main.async {
        switch line.lowercased() {
        case "p": dongle.send(type: 1, name: "PANIC")
        case "c": dongle.send(type: 2, name: "cancel")
        case "t": dongle.send(type: 4, name: "test press")
        case "h": dongle.send(type: 3, name: "heartbeat")
        case "q": exit(0)
        case "": break
        default: print("Keys: p = panic, c = cancel, t = test press, h = heartbeat, q = quit")
        }
    }
}

RunLoop.main.run()
