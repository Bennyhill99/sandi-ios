import AVFoundation
import MediaPlayer
import SwiftUI
import UIKit

/// Demo only: lets a generic Bluetooth selfie remote ("Remote Shutter", "AB Shutter3") trigger SANDI.
///
/// These remotes pair with iOS as a keyboard, and the big "iOS" button sends Volume Up.
/// iOS doesn't let apps read keyboard-type Bluetooth devices, so instead SANDI watches the
/// system volume while it is open on screen. It keeps the volume at a resting level so every
/// press is visible, and puts the volume back afterwards.
///
/// Limits: it only works while SANDI is in the foreground, and the phone's own Volume Up
/// button counts as a press too. There is no signature or replay protection.
@MainActor
final class SelfieRemoteListener: ObservableObject {
    enum StopReason {
        /// Leaving the app or turning the feature off: give the user their volume back.
        case restoreVolume
        /// An emergency started: turn the volume right up for the alarm.
        case alarm
        /// Leave the volume where it is (e.g. the siren was just silenced).
        case keepVolume
    }

    /// What a burst of presses means: one press runs a test, two or more start a panic.
    static func messageType(forPresses count: Int) -> DongleMessageType? {
        switch count {
        case ..<1: nil
        case 1: .test
        default: .panic
        }
    }

    @Published private(set) var isListening = false
    @Published private(set) var lastPress: Date?

    /// Called once a burst of presses has finished, with the number of presses.
    var onPresses: ((Int) -> Void)?

    private static let normalRestingVolume: Float = 0.5
    /// While the siren sounds, rest just below full volume: at 100% a Volume Up press
    /// changes nothing, so it couldn't be seen.
    private static let alarmRestingVolume: Float = 0.94
    private var duringAlarm = false
    private var restingVolume: Float { duringAlarm ? Self.alarmRestingVolume : Self.normalRestingVolume }
    /// Presses closer together than this count as one burst.
    private static let burstGap: Duration = .milliseconds(900)

    private let session = AVAudioSession.sharedInstance()
    private var observation: NSKeyValueObservation?
    private weak var slider: UISlider?
    private var expectedVolume: Float?
    private var userVolume: Float?
    private var pressCount = 0
    private var burstTask: Task<Void, Never>?

    /// The hidden system volume slider, used to put the volume back after each press.
    func attach(_ slider: UISlider) {
        self.slider = slider
        if isListening { setVolume(restingVolume) }
    }

    /// Start listening. `duringAlarm`: an alert is on, so leave its audio setup alone
    /// and keep the volume near full for the siren.
    func start(duringAlarm: Bool = false) {
        if isListening {
            guard duringAlarm != self.duringAlarm else { return }
            self.duringAlarm = duringAlarm
            setVolume(restingVolume)
            return
        }
        self.duringAlarm = duringAlarm
        if !duringAlarm {
            try? session.setCategory(.ambient, options: [.mixWithOthers])
            try? session.setActive(true)
        }
        if userVolume == nil { userVolume = session.outputVolume }
        setVolume(restingVolume)
        observation = session.observe(\.outputVolume, options: [.old, .new]) { [weak self] _, change in
            guard let old = change.oldValue, let new = change.newValue else { return }
            Task { @MainActor in self?.volumeChanged(from: old, to: new) }
        }
        isListening = true
    }

    func stop(_ reason: StopReason) {
        guard isListening else { return }
        observation?.invalidate()
        observation = nil
        burstTask?.cancel()
        burstTask = nil
        pressCount = 0
        isListening = false
        switch reason {
        case .alarm:
            setVolume(1.0)
        case .keepVolume:
            break
        case .restoreVolume:
            if let userVolume { setVolume(userVolume) }
            userVolume = nil
        }
    }

    private func volumeChanged(from old: Float, to new: Float) {
        guard isListening else { return }
        if let expected = expectedVolume, abs(new - expected) < 0.01 {
            // Our own change arriving.
            expectedVolume = nil
            return
        }
        // Remember the level the user picks with Volume Down, so we give that back later.
        guard new > old else {
            if !duringAlarm { userVolume = new }
            setVolume(restingVolume)
            return
        }
        lastPress = Date()
        pressCount += 1
        setVolume(restingVolume)
        burstTask?.cancel()
        burstTask = Task { [weak self] in
            try? await Task.sleep(for: Self.burstGap)
            guard !Task.isCancelled, let self else { return }
            let count = self.pressCount
            self.pressCount = 0
            self.onPresses?(count)
        }
    }

    private func setVolume(_ value: Float) {
        guard let slider, abs(session.outputVolume - value) >= 0.01 else { return }
        expectedVolume = value
        // The slider ignores changes made in the same run loop pass it was created in.
        DispatchQueue.main.async { slider.setValue(value, animated: false) }
    }
}

/// A hidden system volume view. Having one on screen also stops iOS showing its volume
/// overlay on every remote press.
struct HiddenVolumeSlider: UIViewRepresentable {
    let listener: SelfieRemoteListener

    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: CGRect(x: -1000, y: -1000, width: 100, height: 40))
        view.alpha = 0.0001
        view.isUserInteractionEnabled = false
        if let slider = view.subviews.compactMap({ $0 as? UISlider }).first {
            listener.attach(slider)
        }
        return view
    }

    func updateUIView(_ view: MPVolumeView, context: Context) {}
}
