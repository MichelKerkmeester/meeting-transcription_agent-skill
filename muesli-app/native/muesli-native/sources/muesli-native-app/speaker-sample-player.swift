// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Sample Player
// ───────────────────────────────────────────────────────────────
import AVFoundation
import Foundation
import Observation

/// The part of one kept recording that a stored voice sample covers.
struct SpeakerSampleRange {
    /// A stored sample was measured on a recording that can be trimmed afterwards,
    /// so both bounds are pulled back inside the file that remains on disk.
    static func clamped(start: Double, end: Double, fileDuration: Double) -> ClosedRange<Double>? {
        guard start.isFinite, end.isFinite, fileDuration.isFinite, fileDuration > 0 else {
            return nil
        }
        let lower = max(0, start)
        let upper = min(end, fileDuration)
        guard upper > lower else { return nil }
        return lower...upper
    }
}

/// What can be said about a stored sample before any sound is made.
enum SpeakerSamplePlayback: Equatable {
    case ready(ClosedRange<Double>)
    case missingRecording
    case unreadableRecording
    case emptyRange
}

/// Plays one stored voice sample at a time from the operator's own recording file.
@MainActor
@Observable
final class SpeakerSamplePlayer {
    private(set) var playingSampleID: Int64?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var stopTask: Task<Void, Never>?

    init() {}

    /// The file decides the duration, so a sample is only ready when the kept
    /// recording is present and still spans the stored range.
    nonisolated static func playableRange(
        recordingURL: URL?,
        start: Double?,
        end: Double?,
        fileManager: FileManager = .default
    ) -> SpeakerSamplePlayback {
        guard let recordingURL, fileManager.fileExists(atPath: recordingURL.path) else {
            return .missingRecording
        }
        guard let start, let end else { return .emptyRange }

        let fileDuration: Double
        do {
            let file = try AVAudioFile(forReading: recordingURL)
            let sampleRate = file.processingFormat.sampleRate
            guard sampleRate > 0 else { return .unreadableRecording }
            fileDuration = Double(file.length) / sampleRate
        } catch {
            return .unreadableRecording
        }

        guard let range = SpeakerSampleRange.clamped(
            start: start,
            end: end,
            fileDuration: fileDuration
        ) else {
            return .emptyRange
        }
        return .ready(range)
    }

    @discardableResult
    func play(
        sampleID: Int64,
        recordingURL: URL?,
        start: Double?,
        end: Double?
    ) -> SpeakerSamplePlayback {
        stop()
        let result = Self.playableRange(recordingURL: recordingURL, start: start, end: end)
        guard case .ready(let range) = result, let url = recordingURL else { return result }

        let audioPlayer: AVAudioPlayer
        do {
            audioPlayer = try AVAudioPlayer(contentsOf: url)
        } catch {
            return .unreadableRecording
        }

        audioPlayer.currentTime = range.lowerBound
        audioPlayer.play()
        player = audioPlayer
        playingSampleID = sampleID

        stopTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(range.upperBound - range.lowerBound))
            guard !Task.isCancelled, let self, self.playingSampleID == sampleID else { return }
            self.stop()
        }
        return result
    }

    func stop() {
        stopTask?.cancel()
        stopTask = nil
        player?.stop()
        player = nil
        playingSampleID = nil
    }
}
