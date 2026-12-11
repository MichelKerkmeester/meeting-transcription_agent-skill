// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Recording AAC Bitrate Tests
// ───────────────────────────────────────────────────────────────
import AVFoundation
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Meeting recording AAC bitrate")
struct MeetingRecordingAACBitrateTests {

    @Test("picks the highest encoder rate under the target")
    func picksHighestRateUnderTarget() {
        #expect(MeetingRecordingWriter.aacBitRate(channels: 2, applicable: [24_000, 48_000, 96_000]) == 96_000)
        #expect(MeetingRecordingWriter.aacBitRate(channels: 2, applicable: [96_000, 128_000, 160_000]) == 128_000)
        #expect(MeetingRecordingWriter.aacBitRate(channels: 1, applicable: [12_000, 32_000, 48_000]) == 48_000)
        #expect(MeetingRecordingWriter.aacBitRate(channels: 1, applicable: [96_000]) == 96_000)
        #expect(MeetingRecordingWriter.aacBitRate(channels: 1, applicable: [0]) == nil)
    }

    @Test("encoder lists stereo rates up to the target at 16 kHz")
    func encoderListsRatesAt16kHz() {
        let rates = MeetingRecordingWriter.applicableAACBitRates(channels: 2, sampleRate: 16_000)

        #expect(!rates.isEmpty)
        #expect((rates.max() ?? 0) >= 64_000)
    }

    @Test("stereo M4A keeps both channels at a usable bitrate")
    func stereoM4AKeepsChannelsAndRate() async throws {
        let root = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let sourceURL = root.appendingPathComponent("stereo.wav")
        try writeWAV(url: sourceURL, channels: 2)

        let savedURL = try await MeetingRecordingWriter.persistTemporaryRecordingAsync(
            from: sourceURL,
            meetingTitle: "Bitrate",
            startedAt: Date(),
            supportDirectory: root,
            fileFormat: .m4a
        )

        let file = try AVAudioFile(forReading: savedURL)
        #expect(file.fileFormat.channelCount == 2)
        let audioTracks = try await AVURLAsset(url: savedURL).loadTracks(withMediaType: .audio)
        let audioTrack = try #require(audioTracks.first)
        let estimatedDataRate = try await audioTrack.load(.estimatedDataRate)
        #expect(estimatedDataRate >= 70_000)
    }

    @Test("mono M4A uses the higher rate the encoder lists")
    func monoM4AUsesHigherRate() async throws {
        let root = makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: root) }
        let sourceURL = root.appendingPathComponent("mono.wav")
        try writeWAV(url: sourceURL, channels: 1)

        let savedURL = try await MeetingRecordingWriter.persistTemporaryRecordingAsync(
            from: sourceURL,
            meetingTitle: "Bitrate",
            startedAt: Date(),
            supportDirectory: root,
            fileFormat: .m4a
        )

        let file = try AVAudioFile(forReading: savedURL)
        #expect(file.fileFormat.channelCount == 1)
        let audioTracks = try await AVURLAsset(url: savedURL).loadTracks(withMediaType: .audio)
        let audioTrack = try #require(audioTracks.first)
        let estimatedDataRate = try await audioTrack.load(.estimatedDataRate)
        #expect(estimatedDataRate >= 35_000)
    }

    private func makeTemporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-aac-bitrate-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// Deterministic four-second 16 kHz WAV so the encoded file size and rate are stable.
    private func writeWAV(url: URL, channels: UInt16) throws {
        let frameCount = 16_000 * 4
        var samples = [Int16]()
        samples.reserveCapacity(frameCount * Int(channels))
        var noiseState: UInt32 = 0x1234_5678
        for frame in 0..<frameCount {
            let sine = Int16(8000 * sin(2 * Double.pi * 440 * Double(frame) / 16_000))
            noiseState = 1_664_525 &* noiseState &+ 1_013_904_223
            let noise = Int16(Int(noiseState >> 16) % 6001 - 3000)
            if channels == 2 {
                samples.append(sine)
                samples.append(noise)
            } else {
                samples.append(Int16(clamping: Int(sine) + Int(noise)))
            }
        }

        var data = WavWriter.header(dataSize: UInt32(samples.count * 2), channels: channels)
        samples.withUnsafeBufferPointer { data.append(Data(buffer: $0)) }
        try data.write(to: url)
    }
}
