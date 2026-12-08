// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Sample Player Tests
// ───────────────────────────────────────────────────────────────
import AVFoundation
import Foundation
import Testing
@testable import MuesliNativeApp

// Playback is never started, so the suite stays silent. The stored range and
// the recording on disk decide every outcome that can be checked here.
@Suite("Speaker sample player")
struct SpeakerSamplePlayerTests {
    @Test("a range inside the file is kept")
    func rangeInsideFile() {
        #expect(SpeakerSampleRange.clamped(start: 2, end: 5, fileDuration: 10) == 2...5)
    }

    @Test("a range is clamped to the file")
    func rangeClampedToFile() {
        #expect(SpeakerSampleRange.clamped(start: -1, end: 3, fileDuration: 10) == 0...3)
        #expect(SpeakerSampleRange.clamped(start: 8, end: 14, fileDuration: 10) == 8...10)
    }

    @Test("an empty or inverted range has no bounds")
    func rangeWithoutSpan() {
        #expect(SpeakerSampleRange.clamped(start: 12, end: 14, fileDuration: 10) == nil)
        #expect(SpeakerSampleRange.clamped(start: 5, end: 5, fileDuration: 10) == nil)
        #expect(SpeakerSampleRange.clamped(start: 6, end: 2, fileDuration: 10) == nil)
        #expect(SpeakerSampleRange.clamped(start: 1, end: 2, fileDuration: 0) == nil)
    }

    @Test("non-finite values have no bounds")
    func nonFiniteValues() {
        #expect(SpeakerSampleRange.clamped(start: .nan, end: 5, fileDuration: 10) == nil)
        #expect(SpeakerSampleRange.clamped(start: 2, end: .nan, fileDuration: 10) == nil)
        #expect(SpeakerSampleRange.clamped(start: -Double.infinity, end: 5, fileDuration: 10) == nil)
        #expect(SpeakerSampleRange.clamped(start: 2, end: .infinity, fileDuration: 10) == nil)
        #expect(SpeakerSampleRange.clamped(start: 2, end: 5, fileDuration: .nan) == nil)
        #expect(SpeakerSampleRange.clamped(start: 2, end: 5, fileDuration: .infinity) == nil)
    }

    @Test("a missing recording is reported before anything else")
    func missingRecording() {
        let absent = temporaryURL()
        #expect(SpeakerSamplePlayer.playableRange(recordingURL: absent, start: 0.5, end: 1) == .missingRecording)
        #expect(SpeakerSamplePlayer.playableRange(recordingURL: nil, start: 0.5, end: 1) == .missingRecording)
    }

    @Test("a kept recording plays its clamped range")
    func keptRecordingPlaysClampedRange() throws {
        let url = try writeSilentRecording(seconds: 2)
        defer { try? FileManager.default.removeItem(at: url) }
        let playback = SpeakerSamplePlayer.playableRange(recordingURL: url, start: 0.5, end: 5)
        let range = try #require(readyRange(playback))
        #expect(abs(range.lowerBound - 0.5) < 0.01)
        #expect(abs(range.upperBound - 2.0) < 0.01)
    }

    @Test("a sample with no stored range is empty")
    func sampleWithoutStoredRange() throws {
        let url = try writeSilentRecording(seconds: 1)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(SpeakerSamplePlayer.playableRange(recordingURL: url, start: nil, end: 1) == .emptyRange)
        #expect(SpeakerSamplePlayer.playableRange(recordingURL: url, start: 0, end: nil) == .emptyRange)
        #expect(SpeakerSamplePlayer.playableRange(recordingURL: url, start: nil, end: nil) == .emptyRange)
    }

    @Test("a range past the end of the file is empty")
    func rangePastFileEnd() throws {
        let url = try writeSilentRecording(seconds: 2)
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(SpeakerSamplePlayer.playableRange(recordingURL: url, start: 3, end: 4) == .emptyRange)
    }

    @Test("a file that is not audio is unreadable")
    func unreadableFile() throws {
        let url = temporaryURL()
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("not audio".utf8).write(to: url)
        #expect(SpeakerSamplePlayer.playableRange(recordingURL: url, start: 0.5, end: 1) == .unreadableRecording)
    }

    // The recording only needs a duration, so every sample it holds stays silent.
    private func writeSilentRecording(seconds: Double) throws -> URL {
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
        let url = temporaryURL()
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let frameCount = AVAudioFrameCount(seconds * 16_000)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount))
        buffer.frameLength = frameCount
        try file.write(from: buffer)
        return url
    }

    private func temporaryURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-sample-player-\(UUID().uuidString).wav")
    }

    private func readyRange(_ playback: SpeakerSamplePlayback) -> ClosedRange<Double>? {
        guard case let .ready(range) = playback else { return nil }
        return range
    }
}
