// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Recording Channel Tests
// ───────────────────────────────────────────────────────────────
import AVFoundation
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Meeting recording channels")
struct MeetingRecordingChannelTests {
    @Test("a stereo source is averaged into mono chunks")
    func stereoSourceGivesMonoChunks() throws {
        let url = try recording(seconds: 2, channels: [0.25, -0.5])
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let chunk = try firstChunk(from: url, channel: nil)
        #expect(chunk.channels == 1)
        #expect(!chunk.values.isEmpty)
        #expect(chunk.values.allSatisfy { abs($0 - (-0.125)) < 0.01 })
    }

    @Test("a chosen channel keeps only that source")
    func selectedChannelIsKept() throws {
        let url = try recording(seconds: 2, channels: [0.25, -0.5])
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let microphone = try firstChunk(from: url, channel: 0)
        #expect(microphone.channels == 1)
        #expect(!microphone.values.isEmpty)
        #expect(microphone.values.allSatisfy { abs($0 - 0.25) < 0.01 })

        let system = try firstChunk(from: url, channel: 1)
        #expect(system.channels == 1)
        #expect(!system.values.isEmpty)
        #expect(system.values.allSatisfy { abs($0 - (-0.5)) < 0.01 })
    }

    @Test("a mono source ignores an out-of-range channel")
    func monoSourceIgnoresChannel() throws {
        let url = try recording(seconds: 2, channels: [0.3])
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let chunk = try firstChunk(from: url, channel: 1)
        #expect(chunk.channels == 1)
        #expect(!chunk.values.isEmpty)
        #expect(chunk.values.allSatisfy { abs($0 - 0.3) < 0.01 })
    }

    @Test("diarization narrows a chosen channel before resampling")
    func diarizationReaderSelectsChannel() throws {
        let url = try recording(seconds: 2, channels: [0.25, -0.5])
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let selected = try DiarizationPCMWindowReader(url: url, channel: 1)
        let selectedWindow = try selected.next()
        let chosen = try #require(selectedWindow)
        #expect(!chosen.samples.isEmpty)
        #expect(chosen.samples.allSatisfy { abs($0 - (-0.5)) < 0.01 })

        let mixed = try DiarizationPCMWindowReader(url: url)
        let mixedWindow = try mixed.next()
        let averaged = try #require(mixedWindow)
        #expect(!averaged.samples.isEmpty)
        #expect(averaged.samples.allSatisfy { abs($0 - (-0.125)) < 0.01 })
    }

    /// Writes one constant per source channel so a test can tell a copied
    /// channel from an averaged one without depending on signal processing.
    @Test("the recording transcriber hands the chosen channel to the backend")
    func transcriberForwardsTheChannel() async throws {
        let url = try recording(seconds: 2, channels: [0.25, -0.5])
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let result = try await MeetingRecordingTranscriber().transcribe(url: url, channel: 1, infer: { chunk in
            let file = try AVAudioFile(forReading: chunk)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)) else {
                return SpeechTranscriptionResult(text: "", segments: [])
            }
            try file.read(into: buffer)
            let first = buffer.floatChannelData?[0].pointee ?? 0
            return SpeechTranscriptionResult(text: first < -0.4 ? "system" : "other", segments: [])
        }, progress: { _, _ in })
        #expect(result.text.split(separator: " ").allSatisfy { $0 == "system" })
        #expect(!result.text.isEmpty)
    }

    private func recording(seconds: Double, channels: [Float]) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-recording-channel-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("source.wav")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000,
                                                channels: AVAudioChannelCount(channels.count)))
        let frames = AVAudioFrameCount((16_000 * seconds).rounded())
        do {
            let writer = try AVAudioFile(forWriting: url, settings: format.settings,
                                         commonFormat: .pcmFormatFloat32, interleaved: false)
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
            buffer.frameLength = frames
            for (index, value) in channels.enumerated() {
                buffer.floatChannelData![index].initialize(repeating: value, count: Int(frames))
            }
            try writer.write(from: buffer)
        }
        return url
    }

    private func firstChunk(from url: URL, channel: Int?) throws -> (values: [Float], channels: AVAudioChannelCount) {
        let reader = try RecordingAudioWindowReader(url: url, seconds: 1, overlapSeconds: 0, channel: channel)
        defer { reader.close() }
        let window = try reader.next()
        let chunk = try #require(window)
        return try samples(of: chunk.url)
    }

    private func samples(of url: URL) throws -> (values: [Float], channels: AVAudioChannelCount) {
        let file = try AVAudioFile(forReading: url)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                                   frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let values = (0..<Int(buffer.frameLength)).map { buffer.floatChannelData![0][$0] }
        return (values: values, channels: file.processingFormat.channelCount)
    }
}
