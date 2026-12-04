import SwiftUI

/// First-run setup, following the Lovable designs:
/// Welcome -> Your name -> Link your charm -> Emergency contacts -> SANDI SAFE CODE
/// -> What to activate -> Activated.
struct OnboardingView: View {
    enum Step { case welcome, name, link, contacts, pin, features, done }

    @EnvironmentObject private var settings: AppSettings
    @State private var step: Step = .welcome

    var body: some View {
        ZStack {
            SandiBackground()
            Group {
                switch step {
                case .welcome: WelcomeStep { go(.name) }
                case .name: NameStep { go(.link) }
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

// MARK: - Your name

private struct NameStep: View {
    @EnvironmentObject private var settings: AppSettings
    let next: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SetupProgressHeader(step: 1)
            SandiHeading(title: "What should we call you?",
                         subtitle: "We use your name in the app and in the alert your emergency contacts receive.")
                .padding(.top, 36)
            SandiCard(highlighted: true) {
                TextField("Your name", text: $settings.userName)
                    .font(.sandiCardTitle)
                    .textContentType(.name)
                    .submitLabel(.continue)
                    .focused($focused)
                    .onSubmit { if canContinue { next() } }
            }
            .padding(.top, 28)
            Spacer()
            Button("Continue", action: next)
                .buttonStyle(.sandiPrimary)
                .disabled(!canContinue)
                .opacity(canContinue ? 1 : 0.4)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .onAppear { focused = settings.userName.isEmpty }
    }

    private var canContinue: Bool { !settings.userName.trimmingCharacters(in: .whitespaces).isEmpty }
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
            SetupProgressHeader(step: 2)
            SandiHeading(title: "Now let's link\nyour charm",
                         subtitle: "Hold your SANDI Charm nearby — this only takes a moment.")
                .padding(.top, 36)

            CharmView(size: 120, pulsing: started && !connected, dimmed: !connected)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SetupProgressHeader(step: 3)
            SandiHeading(title: "Who should we alert?",
                         subtitle: "Your emergency contacts get a message, with your location if you turn it on, when you press your charm.")
                .padding(.top, 36)

            ScrollView {
                ContactsEditor()
                    .padding(.top, 28)
            }

            Button("Continue", action: next)
                .buttonStyle(.sandiPrimary)
                .disabled(settings.contacts.isEmpty)
                .opacity(settings.contacts.isEmpty ? 0.4 : 1)
            Text(settings.contacts.isEmpty ? "Add at least one contact to continue" : "You can change these any time from the home screen")
                .font(.footnote)
                .foregroundStyle(Color.sandiTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
    }
}

// MARK: - SANDI SAFE CODE (not in the Lovable set; styled to match)

private struct PINStep: View {
    @EnvironmentObject private var pins: PINStore
    let next: () -> Void
    @State private var hadPIN = false

    var body: some View {
        VStack(spacing: 0) {
            SetupProgressHeader(step: 4)
            PINSetupFlow(done: next)
                .padding(.top, 36)
            if hadPIN {
                Button("Keep my current SANDI SAFE CODE", action: next)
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
            SetupProgressHeader(step: 5)
            SandiHeading(title: "Now let’s get you set up",
                         subtitle: "What do you want to activate with your SANDI Charm?")
                .padding(.top, 36)

            ScrollView {
                ActivationOptions()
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
            SetupProgressHeader(step: 5)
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
