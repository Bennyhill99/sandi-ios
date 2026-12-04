# Installing SANDI on test phones

Until the paid Apple Developer account is active, SANDI is installed from the Mac mini
(`~/Dev/Sandi/sandi-ios`) using Andy's free Personal Team. A free team allows 3 phones.

| Phone | Owner | Notes |
| --- | --- | --- |
| iPhone Air "AndyIsCool" | Andy | |
| iPhone 14 "iPhone" | Sarah | Main tester. First installed 4 Dec 2026. |

## First time on a new phone

1. Plug the phone into the Mac mini and unlock it.
2. Tap **Trust** on "Trust This Computer?" and enter the passcode. If it was refused earlier, reset it in
   Settings > General > Transfer or Reset iPhone > Reset > Reset Location & Privacy, then replug.
3. Turn on **Developer Mode** in Settings > Privacy & Security > Developer Mode. The phone restarts; tap Turn On.
4. On the Mac: `xcrun devicectl manage pair --device <UDID>` (find the UDID with `xcrun devicectl list devices`).
5. Build and install (below).
6. On the phone: Settings > General > VPN & Device Management, tap the Apple Development profile, then **Trust**.

## Build and install

```sh
cd ~/Dev/Sandi/sandi-ios
git pull
xcodegen   # clears the team, so pass DEVELOPMENT_TEAM below
xcodebuild -project SANDI.xcodeproj -scheme SANDI -configuration Debug \
  -destination 'id=<UDID>' -derivedDataPath build/device \
  -allowProvisioningUpdates -allowProvisioningDeviceRegistration \
  DEVELOPMENT_TEAM=<team ID> build
xcrun devicectl device install app --device <UDID> build/device/Build/Products/Debug-iphoneos/SANDI.app
```

## Free-account limits

- A free install stops opening **7 days** after it was installed. Plug the phone in and reinstall before then.
- Family Controls (app blocking) and Critical Alerts can't be signed by a free team.

Once the paid account is active, move testers to **TestFlight** (install and update over the air, builds last 90 days).
