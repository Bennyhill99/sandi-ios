# SANDI dongle protocol (v1)

The SANDI dongle and the iPhone talk over Bluetooth Low Energy. The dongle is the
peripheral and the phone is the central. They pair once, then the phone stays
connected in the background and iOS wakes SANDI whenever the dongle sends a message.

## GATT service

| Item | UUID | Properties |
| --- | --- | --- |
| SANDI service | `07B32F54-0CC8-4B01-8CD6-C836E9AD7144` | primary, advertised |
| Alert (dongle to phone) | `76E3DB33-582B-417F-971A-CF7AEA62489D` | notify |
| Control (phone to dongle) | `50B7F9B9-FCD6-4664-AE61-E1BF949BB2CC` | write with response |

The dongle must advertise the SANDI service UUID so the phone can find it.
Production dongles should require bonding with LE Secure Connections.

## Alert message (16 bytes)

| Bytes | Field | Notes |
| --- | --- | --- |
| 0 | Version | `0x01` |
| 1 | Type | `0x01` panic, `0x02` cancel, `0x03` heartbeat, `0x04` test press |
| 2-5 | Counter | Big-endian `uint32`. Must increase with every message. |
| 6 | Battery | 0-100 % |
| 7 | Flags | Reserved, send `0x00` |
| 8-15 | Signature | First 8 bytes of HMAC-SHA256(key, bytes 0-7) |

The app ignores any message with a bad signature, or with a counter that is not
higher than the last one it accepted (replay protection).

## Behaviour

- **Panic:** the full emergency flow starts.
- **Cancel:** sent for the same gesture that raised the alert (a double click on
  the demo clicker; the real charm's gesture is still to be decided). It ends the
  alert completely and contacts are told the user is safe (decided 2026-12-04).
  Cancels in the first 5 seconds of an alert are ignored, so panicked extra presses
  don't call it off. If no alert is running, a cancel is treated as a panic.
  Ending the alert on the phone still needs Face ID or the iPhone passcode, then
  the SANDI SAFE CODE.
- **Heartbeat:** every 60 s. Updates the battery level and "last heard" time.
- **Test press:** runs the alarm and lock screen without contacting anyone.

## Acknowledgement (Control characteristic)

After each accepted message the phone writes 6 bytes:
`0xA1`, the message type, then the 4-byte counter it accepted.
Firmware can use this to flash an LED as confirmation.

## Key

The demo uses one fixed key shared by the app and simulators:

```
4b27c611b5a59dc9139523b08bdc692d56bf85b5a82ade2da41bc396bf627fb4
```

This is for the demo only. Production dongles will have a per-device key agreed during pairing.

## Test vectors (demo key, battery 100 %)

| Message | Hex |
| --- | --- |
| Panic, counter 1 | `0101000000016400daa19c0b7c17b13d` |
| Cancel, counter 2 | `01020000000264005d9f45c3938986da` |
| Heartbeat, counter 3 | `0103000000036400db5996c8e189883b` |
| Test press, counter 4 | `0104000000046400b8037a6beb095aff` |

These work in the nRF Connect app. Set up a GATT server with the service above,
then send the hex as a notification. Use a freshly paired phone, because counters
must go up and these start at 1.
