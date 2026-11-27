import AVFoundation
import Foundation

/// Plays the looping alarm and, if enabled, records audio during an emergency.
final class AudioController {
    private var player: AVAudioPlayer?
    private var recorder: AVAudioRecorder?

    var isAlarmPlaying: Bool { player?.isPlaying ?? false }
    var isRecording: Bool { recorder?.isRecording ?? false }

    func startAlarm(recording: Bool) {
        configureSession(recording: recording)
        guard let url = Bundle.main.url(forResource: "alarm", withExtension: "wav") else { return }
        player = try? AVAudioPlayer(contentsOf: url)
        player?.numberOfLoops = -1
        player?.volume = 1.0
        player?.play()
    }

    func stopAlarm() {
        player?.stop()
        player = nil
        deactivateIfIdle()
    }

    /// Returns the file being recorded to, or nil if recording could not start.
    @discardableResult
    func startRecording() -> URL? {
        guard AVAudioApplication.shared.recordPermission == .granted else { return nil }
        configureSession(recording: true)
        let folder = Self.recordingsFolder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let url = folder.appendingPathComponent("SANDI-\(stamp).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue,
        ]
        recorder = try? AVAudioRecorder(url: url, settings: settings)
        return recorder?.record() == true ? url : nil
    }

    func stopRecording() {
        recorder?.stop()
        recorder = nil
        deactivateIfIdle()
    }

    static var recordingsFolder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Recordings", isDirectory: true)
    }

    static func requestMicrophonePermission() async -> Bool {
        await AVAudioApplication.requestRecordPermission()
    }

    private func configureSession(recording: Bool) {
        let session = AVAudioSession.sharedInstance()
        if recording {
            try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
        } else {
            try? session.setCategory(.playback, mode: .default)
        }
        try? session.setActive(true)
    }

    private func deactivateIfIdle() {
        guard !isAlarmPlaying, !isRecording else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
