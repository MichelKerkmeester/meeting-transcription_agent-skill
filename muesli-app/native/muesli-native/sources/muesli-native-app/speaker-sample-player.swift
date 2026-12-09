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
    /// The file opened but the audio output did not start, so nothing can be heard.
    case couldNotStart
    /// A newer choice or a stop replaced this request before it could sound, so it has nothing to report.
    case superseded
}

/// A sample opened off the main actor. The player is built and started in one task and handed
/// to the main actor once, and nothing else holds it, so the transfer cannot race.
private struct PreparedSpeakerSample: @unchecked Sendable {
    let playback: SpeakerSamplePlayback
    let player: AVAudioPlayer?
}

/// Counts play and stop requests, so the task that opens a sample can see that a newer choice
/// replaced it and stay silent. It also holds the player the task started, so a stop that lands
/// while the task is still running can reach it.
private final class SpeakerSampleRequests: @unchecked Sendable {
    private let lock = NSLock()
    private var latest = 0
    private var started: AVAudioPlayer?

    /// Replaces the current request and hands back the player it started, if any, to be silenced.
    func advance() -> AVAudioPlayer? {
        lock.withLock {
            latest += 1
            defer { started = nil }
            return started
        }
    }

    var current: Int { lock.withLock { latest } }

    /// Keeps a started player where a stop can find it. False means a stop already replaced the
    /// request, so the caller must silence the player itself.
    func hold(_ player: AVAudioPlayer, for request: Int) -> Bool {
        lock.withLock {
            guard latest == request else { return false }
            started = player
            return true
        }
    }
}

/// Plays one stored voice sample at a time from the operator's own recording file.
@MainActor
@Observable
final class SpeakerSamplePlayer {
    private(set) var playingSampleID: Int64?
    @ObservationIgnored private var player: AVAudioPlayer?
    @ObservationIgnored private var stopTask: Task<Void, Never>?
    @ObservationIgnored private let requests = SpeakerSampleRequests()
    private let makePlayer: @Sendable (URL) throws -> AVAudioPlayer

    init(makePlayer: @escaping @Sendable (URL) throws -> AVAudioPlayer = { try AVAudioPlayer(contentsOf: $0) }) {
        self.makePlayer = makePlayer
    }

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

    /// Opening a long recording and starting the audio output can each take longer than a
    /// frame budget allows, so both happen off the main actor.
    @discardableResult
    func play(
        sampleID: Int64,
        recordingURL: URL?,
        start: Double?,
        end: Double?
    ) async -> SpeakerSamplePlayback {
        stop()
        let request = requests.current
        // The row shows its stop control while the file opens, so a second tap stops it.
        playingSampleID = sampleID
        let makePlayer = self.makePlayer
        let requests = self.requests
        let prepared = await Task.detached(priority: .userInitiated) { () -> PreparedSpeakerSample in
            let result = Self.playableRange(recordingURL: recordingURL, start: start, end: end)
            guard case .ready(let range) = result, let url = recordingURL else {
                return PreparedSpeakerSample(playback: result, player: nil)
            }
            do {
                let player = try makePlayer(url)
                player.prepareToPlay()
                player.currentTime = range.lowerBound
                // A refused start leaves no sound, so the row must not keep its stop control.
                if requests.current == request, !player.play() {
                    return PreparedSpeakerSample(playback: .couldNotStart, player: nil)
                }
                // A stop that landed while play() ran could not reach the player, so it is silenced here
                // and never waits for the main actor.
                if !requests.hold(player, for: request) {
                    player.stop()
                }
                return PreparedSpeakerSample(playback: result, player: player)
            } catch {
                return PreparedSpeakerSample(playback: .unreadableRecording, player: nil)
            }
        }.value

        guard request == requests.current else {
            prepared.player?.stop()
            return .superseded
        }
        guard case .ready(let range) = prepared.playback, let audioPlayer = prepared.player else {
            playingSampleID = nil
            return prepared.playback
        }

        player = audioPlayer

        stopTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(range.upperBound - range.lowerBound))
            guard !Task.isCancelled, let self, self.playingSampleID == sampleID else { return }
            self.stop()
        }
        return prepared.playback
    }

    func stop() {
        requests.advance()?.stop()
        stopTask?.cancel()
        stopTask = nil
        player?.stop()
        player = nil
        playingSampleID = nil
    }
}
