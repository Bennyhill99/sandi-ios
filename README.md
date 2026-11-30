# SANDI for iOS (demo)

SANDI turns a small Bluetooth panic button into an emergency response on the user's iPhone.
When the dongle is pressed, SANDI:

- sounds a loud alarm,
- texts the user's emergency contacts a live location link,
- blocks the apps the user chose (e.g. banking) using Screen Time,
- optionally records audio,
- shows a full-screen SANDI lock screen that only the owner can dismiss (Face ID, then the SANDI PIN
  chosen during setup, which is separate from the phone passcode),
  which then sends an "I'm safe" message.

This is the demo build. The dongle is simulated, and texts are only sent when an alert server is configured.

## Build it

You need a Mac with Xcode 15 or later and an iPhone running iOS 17 or later.

```sh
brew install xcodegen
git clone https://github.com/Bennyhill99/sandi-ios.git
cd sandi-ios
xcodegen            # creates SANDI.xcodeproj
open SANDI.xcodeproj
```

In Xcode, choose the **SANDI** target, open **Signing & Capabilities**, and pick your team.
Then plug in your iPhone and press Run.

Some features need a paid Apple Developer account:

| Feature | Free Apple ID | Paid developer account | App Store release |
| --- | --- | --- | --- |
| Bluetooth, alarm, lock screen, contacts | Yes | Yes | Yes |
| Block apps (Family Controls) | No | Yes (development) | Needs Apple's approval |
| Alarm on silent (Critical Alerts) | No | No | Needs Apple's approval |

Family Controls is switched off in `project.yml` for now, because free (personal) teams
can't sign it. App blocking shows "Allow Screen Time access" but won't work until it is turned back on.
Once the paid developer account is active, uncomment the Family Controls line in `project.yml`
and run `xcodegen` again.

## Simulating the dongle

1. **In the app:** the home screen has a "Demo: dongle simulator" section with Panic, Test and Heartbeat buttons.
2. **Over real Bluetooth from your Mac:** run `swift tools/sandi-dongle-sim.swift`, then tap **Pair dongle**
   in the app. Type `p` and Enter to send a panic. This works with the phone locked in your pocket.

The message format is in [docs/dongle-protocol.md](docs/dongle-protocol.md).

## Project layout

| Folder | Contents |
| --- | --- |
| `SANDI/Dongle` | Bluetooth connection, message format, signature and replay checks |
| `SANDI/Emergency` | Emergency sequence: alarm, recording, notifications, app blocking, location, alert server client |
| `SANDI/Views` | SwiftUI screens (placeholders until the Lovable designs are applied) |
| `SANDITests` | Unit tests for the dongle message format |
| `tools` | Mac dongle simulator |

## Known limits

- If the user force-quits SANDI, iOS stops it from listening to the dongle until it is opened again.
- Recording is most reliable when SANDI is open. Starting it from the background still needs testing on a device.
- The alert server (texts and live location page) is the next piece of work. Until then alerts run in demo mode.
