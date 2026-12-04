import SwiftUI

/// First-run setup, following the Lovable designs:
/// Welcome -> Link your charm -> Emergency contacts -> SANDI PIN -> What to activate -> Activated.
struct OnboardingView: View {
    enum Step { case welcome, link, contacts, pin, features, done }

    @EnvironmentObject private var settings: AppSettings
    @State private var step: Step = .welcome

    var body: some View {
        ZStack {
            SandiBackground()
            Group {
                switch step {
                case .welcome: WelcomeStep { go(.link) }
                case .link: LinkCharmStep { go(.contacts) }
                case .contacts: ContactsStep { go(.pin) }
                case .pin: PINStep { go(.features) }
                case .features: FeaturesStep { go(.done) }
                case .done: ActivatedStep { settings.hasOnboarded = true }
                }
            }
            .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                    removal: .opacity))
        }
    }

    private func go(_ next: Step) {
        withAnimation(.easeInOut(duration: 0.35)) { step = next }
    }
}

// MARK: - Welcome

private struct WelcomeStep: View {
    @EnvironmentObject private var settings: AppSettings
    let next: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()
            SandiLogo(markSize: 84)
            Spacer().frame(height: 72)
            Group {
                if settings.userName.isEmpty {
                    Text("Welcome to SANDI")
                } else {
                    Text("Hi \(firstName),\nwelcome to SANDI")
                }
            }
            .font(.sandiDisplay)
            .multilineTextAlignment(.center)
            .foregroundStyle(.white)
            Text("Your charm is a quiet companion.\nJust press and hold to stay safe.")
                .font(.sandiBody)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.sandiSecondary)
                .padding(.top, 20)
            Spacer()
            Button("Get started", action: next)
                .buttonStyle(.sandiPrimary)
            Text("Takes about a minute")
                .font(.footnote)
                .foregroundStyle(Color.sandiTertiary)
                .padding(.top, 14)
        }
        .padding(.horizontal, 28)
        .padding(.bottom, 12)
    }

    private var firstName: String {
        settings.userName.split(separator: " ").first.map(String.init) ?? settings.userName
    }
}

// MARK: - Link your charm

private struct LinkCharmStep: View {
    @EnvironmentObject private var dongle: DongleManager
    let next: () -> Void
    @State private var started = false
    @State private var timedOut = false

    private enum CardState { case active, pending, done }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Scrolls on smaller phones so the buttons below always stay on screen.
            ScrollView {
            VStack(alignment: .leading, spacing: 0) {
            SetupProgressHeader(step: 1)
            SandiHeading(title: "We first need to\nlink your device",
                         subtitle: "Hold your SANDI Charm nearby — this only takes a moment.")
                .padding(.top, 36)

            CharmView(size: 140, pulsing: started && !connected)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)

            VStack(spacing: 14) {
                stepCard("Wake your charm",
                         "Press and hold the SANDI Charm for 3 seconds until it glows.",
                         state: started || connected ? .done : .active)
                stepCard("Turn on Bluetooth",
                         bluetoothBlocked ? bluetoothProblem : "We use Bluetooth to stay connected to your charm.",
                         state: !started ? .pending : (bluetoothBlocked ? .active : .done))
                stepCard("Pairing",
                         connected ? "Your charm is connected." : "Keep the charm close to your phone while we connect.",
                         state: connected ? .done : (started && !bluetoothBlocked ? .active : .pending))
            }

            }
            }
            .scrollBounceBehavior(.basedOnSize)

            Spacer(minLength: 12)

            if connected {
                Button("Continue", action: next).buttonStyle(.sandiPrimary)
            } else {
                Button(started ? "Searching…" : (timedOut ? "Try again" : "Connect via Bluetooth")) {
                    started = true
                    timedOut = false
                    dongle.startPairing()
                    Task {
                        try? await Task.sleep(for: .seconds(30))
                        guard started, !connected else { return }
                        dongle.cancelPairing()
                        started = false
                        timedOut = true
                    }
                }
                .buttonStyle(.sandiPrimary)
                .disabled(started && !bluetoothBlocked)
            }
            if timedOut {
                Text("No SANDI charm found. If you're using a selfie remote, skip this step and turn it on later in Settings > Demo charm.")
                    .font(.footnote)
                    .foregroundStyle(.orange)
                    .padding(.top, 10)
            }
            Button("Skip for now (selfie remote or demo simulator)", action: next)
                .font(.footnote)
                .foregroundStyle(Color.sandiTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .onAppear { if dongle.status == .connected { started = true } }
    }

    private var connected: Bool { dongle.status == .connected }
    private var bluetoothBlocked: Bool { dongle.status == .bluetoothOff || dongle.status == .unauthorized }
    private var bluetoothProblem: String {
        dongle.status == .unauthorized
            ? "Allow Bluetooth for SANDI in Settings > Privacy & Security > Bluetooth."
            : "Bluetooth is off. Turn it on in Control Centre."
    }

    private func stepCard(_ title: String, _ subtitle: String, state: CardState) -> some View {
        SandiCard(highlighted: state == .active) {
            HStack(alignment: .top, spacing: 16) {
                IconBadge(systemName: state == .done ? "checkmark" : "dot.radiowaves.left.and.right",
                          active: state != .pending, size: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.sandiCardTitle)
                        .foregroundStyle(state == .pending ? Color.sandiTertiary : .white)
                    Text(subtitle).font(.subheadline)
                        .foregroundStyle(state == .pending ? Color.sandiTertiary : Color.sandiSecondary)
                }
            }
        }
    }
}

// MARK: - Emergency contacts (not in the Lovable set; styled to match)

private struct ContactsStep: View {
    @EnvironmentObject private var settings: AppSettings
    let next: () -> Void
    @State private var showingAdd = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SetupProgressHeader(step: 2)
            SandiHeading(title: "Who should we alert?",
                         subtitle: "Your trusted circle gets a text with your live location when you press your charm.")
                .padding(.top, 36)

            ScrollView {
                VStack(spacing: 14) {
                    SandiCard {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Your name").font(.subheadline).foregroundStyle(Color.sandiSecondary)
                            TextField("Shown to your contacts", text: $settings.userName)
                                .font(.sandiCardTitle)
                                .textContentType(.name)
                        }
                    }
                    ForEach(settings.contacts) { contact in
                        SandiCard(highlighted: true) {
                            HStack(spacing: 16) {
                                IconBadge(systemName: "person.fill", size: 44)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(contact.name).font(.sandiCardTitle)
                                    Text(contact.phone).font(.subheadline).foregroundStyle(Color.sandiSecondary)
                                }
                                Spacer()
                                Button {
                                    settings.contacts.removeAll { $0.id == contact.id }
                                } label: {
                                    Image(systemName: "xmark").foregroundStyle(Color.sandiTertiary)
                                }
                            }
                        }
                    }
                    Button {
                        PhoneContactPicker.present { add($0) }
                    } label: {
                        SandiCard(highlighted: settings.contacts.isEmpty) {
                            HStack(spacing: 16) {
                                IconBadge(systemName: "person.crop.circle.badge.plus", size: 44)
                                Text("Choose from my contacts").font(.sandiCardTitle).foregroundStyle(.white)
                            }
                        }
                    }
                    Button { showingAdd = true } label: {
                        SandiCard {
                            HStack(spacing: 16) {
                                IconBadge(systemName: "plus", active: false, size: 44)
                                Text("Enter a number").font(.sandiCardTitle).foregroundStyle(.white)
                            }
                        }
                    }
                }
                .padding(.top, 28)
            }

            Button("Continue", action: next)
                .buttonStyle(.sandiPrimary)
                .disabled(settings.contacts.isEmpty)
                .opacity(settings.contacts.isEmpty ? 0.4 : 1)
            Text(settings.contacts.isEmpty ? "Add at least one contact to continue" : "You can change these any time in settings")
                .font(.footnote)
                .foregroundStyle(Color.sandiTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .sheet(isPresented: $showingAdd) {
            AddContactView { add($0) }
        }
    }

    private func add(_ contact: EmergencyContact) {
        guard !settings.contacts.contains(where: { $0.phone == contact.phone }) else { return }
        settings.contacts.append(contact)
    }
}

// MARK: - SANDI PIN (not in the Lovable set; styled to match)

private struct PINStep: View {
    @EnvironmentObject private var pins: PINStore
    let next: () -> Void
    @State private var hadPIN = false

    var body: some View {
        VStack(spacing: 0) {
            SetupProgressHeader(step: 3)
            PINSetupFlow(done: next)
                .padding(.top, 36)
            if hadPIN {
                Button("Keep my current PIN", action: next)
                    .font(.footnote)
                    .foregroundStyle(Color.sandiTertiary)
                    .padding(.top, 8)
            }
        }
        .onAppear { hadPIN = pins.hasPIN }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }
}

// MARK: - What to activate

private struct FeaturesStep: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var blocker: AppBlocker
    @EnvironmentObject private var location: LocationService
    let next: () -> Void
    @State private var asking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SetupProgressHeader(step: 4)
            SandiHeading(title: "Now let’s get you set up",
                         subtitle: "What do you want to activate with your SANDI Charm?")
                .padding(.top, 36)

            ScrollView {
                VStack(spacing: 14) {
                    FeatureToggleCard(icon: "light.beacon.max",
                                      title: "Loud siren alarm",
                                      subtitle: "A loud siren sounds from your phone to draw attention.",
                                      isOn: $settings.sirenEnabled)
                    FeatureToggleCard(icon: "lock",
                                      title: "Lock my phone",
                                      subtitle: "SANDI locks the screen and blocks your banking apps.",
                                      isOn: $settings.lockEnabled)
                    FeatureToggleCard(icon: "message",
                                      title: "Message my emergency contacts",
                                      subtitle: "Sends an alert to your trusted circle.",
                                      isOn: $settings.messageContactsEnabled)
                    FeatureToggleCard(icon: "mappin.and.ellipse",
                                      title: "Share the location of my phone and my SANDI charm with emergency contacts",
                                      subtitle: "Both devices stream their live position to your trusted circle.",
                                      isOn: $settings.shareLocationEnabled)
                    FeatureToggleCard(icon: "waveform",
                                      title: "Record audio",
                                      subtitle: "Records what's happening, saved on this phone only.",
                                      isOn: $settings.recordingEnabled)
                }
                .padding(.top, 28)
            }

            Button(asking ? "Just a moment…" : "Finish setup") {
                Task { await finish() }
            }
            .buttonStyle(.sandiPrimary)
            .disabled(asking)
            Text("You can change these any time in settings")
                .font(.footnote)
                .foregroundStyle(Color.sandiTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }

    /// Ask only for the permissions the chosen features need.
    private func finish() async {
        asking = true
        _ = await NotificationService.requestPermission()
        if settings.shareLocationEnabled { location.requestPermission() }
        if settings.lockEnabled { await blocker.requestAuthorization() }
        if settings.recordingEnabled { _ = await AudioController.requestMicrophonePermission() }
        asking = false
        next()
    }
}

// MARK: - Activated

private struct ActivatedStep: View {
    @EnvironmentObject private var settings: AppSettings
    let done: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            SetupProgressHeader(step: 4)
            Spacer()
            CharmView(size: 200)
            Label("Setup complete", systemImage: "checkmark")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.sandiMint)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .overlay(Capsule().stroke(Color.sandiMint.opacity(0.45)))
                .padding(.top, 56)
            Text("Your SANDI charm\nis now activated")
                .font(.sandiDisplay)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
                .padding(.top, 24)
            Text(subtitle)
                .font(.sandiBody)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.sandiSecondary)
                .padding(.top, 16)
            Spacer()
            Button("Done", action: done).buttonStyle(.sandiPrimary)
            SandiLogo(markSize: 28, showWordmark: false)
                .opacity(0.6)
                .padding(.top, 20)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }

    private var subtitle: String {
        let first = settings.userName.split(separator: " ").first.map(String.init)
        return "Everything is armed and ready\(first.map { ", \($0)" } ?? ""). Press your charm any time you need help."
    }
}
