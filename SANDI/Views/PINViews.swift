import LocalAuthentication
import SwiftUI
import UIKit

/// Six dots and a number pad, styled to match the SANDI lock screen.
/// Calls `onComplete` once all digits are in; the parent clears `entry` to start again.
struct PINPad: View {
    @Binding var entry: String
    var message: String? = nil
    var isError = false
    var disabled = false
    let onComplete: (String) -> Void

    @State private var shake: CGFloat = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 18) {
                ForEach(0..<PINStore.length, id: \.self) { i in
                    Circle()
                        .fill(i < entry.count ? Color.sandiMint : Color.clear)
                        .overlay(Circle().stroke(i < entry.count ? Color.sandiMint : Color.white.opacity(0.35), lineWidth: 1.5))
                        .frame(width: 16, height: 16)
                }
            }
            .modifier(Shake(amount: shake))
            .accessibilityElement()
            .accessibilityLabel("\(entry.count) of \(PINStore.length) digits entered")

            Text(message ?? " ")
                .font(.footnote.weight(isError ? .semibold : .regular))
                .foregroundStyle(isError ? Color.sandiAlert : Color.sandiSecondary)
                .multilineTextAlignment(.center)
                .frame(minHeight: 36)
                .padding(.top, 14)

            VStack(spacing: 14) {
                ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]], id: \.self) { row in
                    HStack(spacing: 22) { ForEach(row, id: \.self) { key($0) } }
                }
                HStack(spacing: 22) {
                    Color.clear.frame(width: 76, height: 76)
                    key("0")
                    Button {
                        if !entry.isEmpty { entry.removeLast() }
                    } label: {
                        Image(systemName: "delete.left")
                            .font(.title2)
                            .foregroundStyle(.white)
                            .frame(width: 76, height: 76)
                    }
                    .accessibilityLabel("Delete")
                    .disabled(disabled || entry.isEmpty)
                }
            }
            .padding(.top, 8)
        }
        .onChange(of: isError) { _, error in
            guard error else { return }
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            withAnimation(.linear(duration: 0.4)) { shake += 1 }
        }
    }

    private func key(_ digit: String) -> some View {
        Button {
            guard entry.count < PINStore.length else { return }
            entry.append(digit)
            if entry.count == PINStore.length { onComplete(entry) }
        } label: {
            Text(digit)
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(.white)
                .frame(width: 76, height: 76)
                .background(Color.white.opacity(0.08), in: Circle())
                .overlay(Circle().stroke(Color.sandiCardBorder))
        }
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
    }
}

private struct Shake: GeometryEffect {
    var amount: CGFloat
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(amount * .pi * 4), y: 0))
    }
}

/// Choose a new SANDI PIN: enter, then confirm. If `askCurrent` is set and a PIN exists,
/// the current PIN is checked first (used by "Change PIN" in settings).
struct PINSetupFlow: View {
    @EnvironmentObject private var pins: PINStore
    var askCurrent = false
    let done: () -> Void

    private enum Stage { case current, choose, confirm }
    @State private var stage: Stage = .choose
    @State private var entry = ""
    @State private var chosen = ""
    @State private var message: String?
    @State private var isError = false

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.sandiTitle)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.sandiBody)
                .foregroundStyle(Color.sandiSecondary)
                .multilineTextAlignment(.center)
                .frame(minHeight: 72, alignment: .top)
                .padding(.top, 12)
            Spacer(minLength: 24)
            PINPad(entry: $entry, message: message, isError: isError, onComplete: submit)
            Spacer(minLength: 12)
            if stage == .confirm {
                Button("Start again") { reset(to: .choose, message: nil) }
                    .font(.footnote)
                    .foregroundStyle(Color.sandiTertiary)
            } else if stage == .current {
                Button("Forgot your code?") { Task { await forgot() } }
                    .font(.footnote)
                    .foregroundStyle(Color.sandiTertiary)
            }
        }
        .onAppear { if askCurrent && pins.hasPIN { stage = .current } }
    }

    private var title: String {
        switch stage {
        case .current: "Enter your current SANDI SAFE CODE"
        case .choose: "Choose a SANDI SAFE CODE"
        case .confirm: "Enter it again"
        }
    }

    private var subtitle: String {
        switch stage {
        case .current: "To change your code, first confirm the one you have now."
        case .choose: "Six digits. After Face ID or your phone passcode, you'll need it to turn off an alert, so make it memorable. Use a different code from your phone's passcode."
        case .confirm: "Type the same six digits to confirm."
        }
    }

    private func submit(_ pin: String) {
        switch stage {
        case .current:
            switch pins.verify(pin) {
            case .correct: reset(to: .choose, message: nil)
            case .wrong(let left): fail("Wrong code. \(left) \(left == 1 ? "try" : "tries") left.")
            case .locked(let until): fail("Too many wrong tries. Try again after \(until.formatted(date: .omitted, time: .shortened)).")
            }
        case .choose:
            if PINStore.isTooSimple(pin) {
                fail("That code is too easy to guess. Avoid repeated digits or runs like 123456.")
            } else {
                chosen = pin
                reset(to: .confirm, message: nil)
            }
        case .confirm:
            guard pin == chosen else {
                reset(to: .choose, message: "Those didn't match. Choose your code again.", error: true)
                return
            }
            do {
                try pins.setPIN(pin)
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                done()
            } catch {
                fail("Couldn't save your code. Please try again.")
            }
        }
    }

    /// Outside an emergency, the phone's owner can reset a forgotten PIN with Face ID or the passcode.
    private func forgot() async {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error),
              (try? await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                 localizedReason: "Confirm it's you to reset your SANDI SAFE CODE")) == true
        else { return }
        reset(to: .choose, message: nil)
    }

    private func fail(_ text: String) {
        reset(to: stage, message: text, error: true)
    }

    private func reset(to next: Stage, message text: String?, error: Bool = false) {
        isError = false
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(error ? 250 : 120))
            withAnimation(.easeInOut(duration: 0.2)) {
                stage = next
                entry = ""
                message = text
                isError = error
            }
        }
    }
}

/// Settings screen for changing the PIN.
struct ChangePINView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            SandiBackground()
            PINSetupFlow(askCurrent: true) { dismiss() }
                .padding(.horizontal, 24)
                .padding(.vertical, 24)
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Shown once to people who set SANDI up before PINs existed.
struct CreatePINPrompt: View {
    var body: some View {
        ZStack {
            SandiBackground()
            VStack(spacing: 0) {
                CharmView(size: 64)
                    .frame(height: 110)
                PINSetupFlow { }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 24)
        }
    }
}
