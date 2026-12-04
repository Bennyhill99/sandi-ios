import SwiftUI

/// The five things a charm press can do. Used in setup and in "What your charm activates".
struct ActivationOptions: View {
    @EnvironmentObject private var settings: AppSettings
    /// Show the link to choose banking apps under "Lock my phone" (not during setup).
    var showBlockedApps = false

    var body: some View {
        VStack(spacing: 14) {
            FeatureToggleCard(icon: "light.beacon.max",
                              title: "Loud siren alarm",
                              subtitle: "A loud siren sounds from your phone to draw attention.",
                              isOn: $settings.sirenEnabled)
            FeatureToggleCard(icon: "lock",
                              title: "Lock my phone",
                              subtitle: "SANDI locks your phone with a SANDI SAFE screen. To unlock it you need Face ID or your passcode, plus your SANDI SAFE CODE.",
                              isOn: $settings.lockEnabled)
            if showBlockedApps && settings.lockEnabled {
                BlockedAppsLink()
            }
            FeatureToggleCard(icon: "message",
                              title: "Message my emergency contacts",
                              subtitle: "Sends a message alert to your selected contacts.",
                              isOn: $settings.messageContactsEnabled)
            FeatureToggleCard(icon: "mappin.and.ellipse",
                              title: "Share phone location",
                              subtitle: "Shares your phone's location with your selected contacts.",
                              isOn: $settings.shareLocationEnabled)
            FeatureToggleCard(icon: "waveform",
                              title: "Record audio",
                              subtitle: "Your phone records what is happening (only saved on this phone).",
                              isOn: $settings.recordingEnabled)
        }
    }

    /// Short summary for the home screen, e.g. "Siren, lock, message, location".
    static func summary(_ settings: AppSettings) -> String {
        var parts: [String] = []
        if settings.sirenEnabled { parts.append("siren") }
        if settings.lockEnabled { parts.append("lock") }
        if settings.messageContactsEnabled { parts.append("message") }
        if settings.shareLocationEnabled { parts.append("location") }
        if settings.recordingEnabled { parts.append("record") }
        guard !parts.isEmpty else { return "Nothing turned on" }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}

/// Under "Lock my phone": the banking and payment apps SANDI also blocks.
private struct BlockedAppsLink: View {
    @EnvironmentObject private var blocker: AppBlocker

    var body: some View {
        NavigationLink { BlockedAppsView() } label: {
            RowCard(icon: "lock.app.dashed",
                    title: "Also block banking apps",
                    detail: blocker.isAuthorized ? "\(blocker.pickedCount) chosen" : "Needs Screen Time access")
        }
        .buttonStyle(.plain)
        .padding(.leading, 24)
    }
}

/// "What your charm activates", opened from the home screen.
struct ActivationSettingsView: View {
    var body: some View {
        ZStack {
            SandiBackground()
            ScrollView {
                VStack(spacing: 14) {
                    SandiHeading(title: "What your charm activates",
                                 subtitle: "Choose what happens when you press your charm.")
                        .padding(.bottom, 14)
                    ActivationOptions(showBlockedApps: true)
                }
                .padding(24)
            }
        }
    }
}
