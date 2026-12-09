// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Playback Export Tests
// ───────────────────────────────────────────────────────────────
import AVFoundation
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

/// Records where playback was started, because the first start of the audio output is slow.
private final class StartProbePlayer: AVAudioPlayer {
    var probe: SampleOpenProbe?

    override func play() -> Bool {
        probe?.recordStart(onMainThread: Thread.isMainThread)
        return super.play()
    }
}

private final class SampleOpenProbe: @unchecked Sendable {
    private var starts: [Bool] = []
    private let lock = NSLock()
    private var recorded: Bool?

    var openedOnMainThread: Bool? { lock.withLock { recorded } }

    func record(onMainThread: Bool) {
        lock.withLock { recorded = onMainThread }
    }

    /// One entry per start, true when it ran on the main thread.
    var startedOnMainThread: [Bool] { lock.withLock { starts } }

    func recordStart(onMainThread: Bool) {
        lock.withLock { starts.append(onMainThread) }
    }
}

@Suite("Speaker export and sample playback paths", .serialized)
struct SpeakerPlaybackExportTests {

    @Test("The automatic export writes the applied speaker name")
    func automaticExportWritesAppliedName() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportMarkdownContent = MeetingExportContent.transcript.rawValue
        config.autoExportFileFormat = MeetingAutoExportFileFormat.markdown.rawValue

        exporter.exportIfConfigured(
            meeting: makeMeeting(),
            config: config,
            speakerNames: ["Speaker 1": "Person A"]
        )

        let url = try #require(await waitForMarkdown(in: destination))
        let written = try String(contentsOf: url, encoding: .utf8)
        #expect(written.contains("Person A:"))
        #expect(written.contains("Speaker 1:") == false)
    }

    @Test("A silent sample starts and stops playback")
    @MainActor
    func silentSampleStartsAndStops() async throws {
        // A range this long outlasts the assertion, so a busy host cannot reach its end first.
        let url = try writeSilentRecording(seconds: 5)
        defer { try? FileManager.default.removeItem(at: url) }
        let sampleID: Int64 = 7
        let player = SpeakerSamplePlayer()

        let playback = await player.play(sampleID: sampleID, recordingURL: url, start: 0, end: 5)
        let range = try #require(readyRange(playback))
        #expect(abs(range.lowerBound) < 0.001)
        #expect(abs(range.upperBound - 5) < 0.01)
        #expect(player.playingSampleID == sampleID)

        player.stop()
        #expect(player.playingSampleID == nil)
    }

    @Test("a sample file is opened off the main thread")
    @MainActor
    func sampleFileOpensOffTheMainThread() async throws {
        let url = try writeSilentRecording(seconds: 1)
        defer { try? FileManager.default.removeItem(at: url) }
        let probe = SampleOpenProbe()
        let player = SpeakerSamplePlayer(makePlayer: { url in
            probe.record(onMainThread: Thread.isMainThread)
            return try AVAudioPlayer(contentsOf: url)
        })

        _ = await player.play(sampleID: 3, recordingURL: url, start: 0, end: 1)
        player.stop()

        #expect(probe.openedOnMainThread == false)
    }

    @Test("a sample starts playing off the main thread")
    @MainActor
    func sampleStartsOffTheMainThread() async throws {
        let url = try writeSilentRecording(seconds: 5)
        defer { try? FileManager.default.removeItem(at: url) }
        let probe = SampleOpenProbe()
        let player = SpeakerSamplePlayer(makePlayer: { url in
            let audioPlayer = try StartProbePlayer(contentsOf: url)
            audioPlayer.probe = probe
            return audioPlayer
        })

        let playback = await player.play(sampleID: 5, recordingURL: url, start: 0, end: 5)

        #expect(readyRange(playback) != nil)
        #expect(player.playingSampleID == 5)
        #expect(probe.startedOnMainThread == [false])
        player.stop()
    }

    @Test("a stop while a sample is opening keeps it silent")
    @MainActor
    func stopWhileOpeningKeepsSilence() async throws {
        let url = try writeSilentRecording(seconds: 1)
        defer { try? FileManager.default.removeItem(at: url) }
        let opening = DispatchSemaphore(value: 0)
        let release = DispatchSemaphore(value: 0)
        let probe = SampleOpenProbe()
        let player = SpeakerSamplePlayer(makePlayer: { url in
            opening.signal()
            _ = release.wait(timeout: .now() + 20)
            let audioPlayer = try StartProbePlayer(contentsOf: url)
            audioPlayer.probe = probe
            return audioPlayer
        })

        let play = Task { @MainActor in
            await player.play(sampleID: 4, recordingURL: url, start: 0, end: 1)
        }
        let started = await Task.detached { opening.wait(timeout: .now() + 20) == .success }.value
        #expect(started)
        // The row shows its stop control while the file is still opening.
        #expect(player.playingSampleID == 4)
        player.stop()
        release.signal()
        let playback = await play.value

        #expect(readyRange(playback) != nil)
        #expect(player.playingSampleID == nil)
        #expect(probe.startedOnMainThread.isEmpty)
    }

    /// The detached export task reports nothing back, so the finished file is the only
    /// signal that the work is done. The branding footer is written last, which makes
    /// its presence mean the whole file is on disk.
    private func waitForMarkdown(in folder: URL, seconds: Double = 30) async -> URL? {
        let footer = MeetingExportBranding.markdownFooter
        let deadline = Date().addingTimeInterval(seconds)
        while Date() < deadline {
            if let url = completedMarkdown(in: folder, footer: footer) {
                return url
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return nil
    }

    private func completedMarkdown(in folder: URL, footer: String) -> URL? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names.sorted() where name.hasSuffix(".md") {
            let url = folder.appendingPathComponent(name)
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            if text.hasSuffix(footer) {
                return url
            }
        }
        return nil
    }

    private func makeMeeting(
        id: Int64 = 1,
        title: String = "Weekly Standup",
        startTime: String = "2026-04-14T10:00:00",
        rawTranscript: String = "[00:00:05] You: synthetic opening\n[00:00:10] Speaker 1: synthetic answer",
        formattedNotes: String = "## Key Points\n\n- Synthetic note"
    ) -> MeetingRecord {
        MeetingRecord(
            id: id,
            title: title,
            startTime: startTime,
            durationSeconds: 1800,
            rawTranscript: rawTranscript,
            formattedNotes: formattedNotes,
            wordCount: 42,
            folderID: nil,
            selectedTemplateName: "Default",
            selectedTemplateKind: .builtin
        )
    }

    private func makeTemporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-export-playback-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    // The recording only needs a duration, so every frame it holds stays silent.
    private func writeSilentRecording(seconds: Double) throws -> URL {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-export-playback-\(UUID().uuidString).wav")
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let frameCount = AVAudioFrameCount(seconds * 16_000)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
        buffer.frameLength = frameCount
        try file.write(from: buffer)
        return url
    }

    private func readyRange(_ playback: SpeakerSamplePlayback) -> ClosedRange<Double>? {
        guard case let .ready(range) = playback else { return nil }
        return range
    }
}
