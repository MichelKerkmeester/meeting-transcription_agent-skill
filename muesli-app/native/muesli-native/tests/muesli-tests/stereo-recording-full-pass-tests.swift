// ───────────────────────────────────────────────────────────────
// MODULE: Stereo Recording Full Pass Tests
// ───────────────────────────────────────────────────────────────
import AVFoundation
import FluidAudio
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

/// Records the channels a closure was asked to transcribe.
private actor ChannelRecorder {
    private(set) var values: [Int] = []

    func record(_ channel: Int) {
        values.append(channel)
    }
}

@Suite("Stereo recording full pass")
struct StereoRecordingFullPassTests {
    private static let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private static func transcription(channel: Int) -> SpeechTranscriptionResult {
        if channel == StereoRecordingFullPass.microphoneChannel {
            return SpeechTranscriptionResult(
                text: "hello from here",
                segments: [SpeechSegment(start: 0, end: 2, text: "hello from here")]
            )
        }
        return SpeechTranscriptionResult(
            text: "hello from there",
            segments: [SpeechSegment(start: 3, end: 5, text: "hello from there")]
        )
    }

    private static func voicePrint() -> SpeakerPrint {
        SpeakerPrint(embedding: [1, 0], speechSeconds: 2, longestStart: 3, longestEnd: 5)
    }

    private static func line(with label: String, in transcript: String) -> String? {
        transcript.split(separator: "\n").map(String.init).first { $0.contains("\(label):") }
    }

    @Test("the microphone reads You and the system reads its diarized speaker")
    func labelsMicrophoneYouAndSystemBySpeaker() async throws {
        let outcome = try await StereoRecordingFullPass.run(
            transcribe: { channel in Self.transcription(channel: channel) },
            diarize: { _ in
                (segments: [TimedSpeakerSegment(speakerId: "1", embedding: [], startTimeSeconds: 3,
                                                endTimeSeconds: 5, qualityScore: 1)],
                 prints: ["1": Self.voicePrint()])
            },
            diarizeMicrophone: false,
            meetingStart: Self.meetingStart
        )

        let lines = outcome.transcript.split(separator: "\n").map(String.init)
        let microphoneLine = try #require(Self.line(with: "You", in: outcome.transcript))
        let systemLine = try #require(Self.line(with: "Speaker 1", in: outcome.transcript))
        #expect(microphoneLine.contains("hello from here"))
        #expect(systemLine.contains("hello from there"))
        #expect(lines.first == microphoneLine)
        #expect(outcome.warning == nil)
        #expect(outcome.routes.map(\.route) == [.system])
    }

    @Test("microphone diarization, when on, runs on channel 0 and keeps its own route")
    func microphoneDiarizationUsesTheMicrophoneChannel() async throws {
        let diarized = ChannelRecorder()
        let outcome = try await StereoRecordingFullPass.run(
            transcribe: { channel in Self.transcription(channel: channel) },
            diarize: { channel in
                await diarized.record(channel)
                return (segments: [TimedSpeakerSegment(speakerId: "1", embedding: [], startTimeSeconds: 0,
                                                       endTimeSeconds: 5, qualityScore: 1)],
                        prints: ["1": Self.voicePrint()])
            },
            diarizeMicrophone: true,
            meetingStart: Self.meetingStart
        )

        #expect(await diarized.values == [StereoRecordingFullPass.systemChannel, StereoRecordingFullPass.microphoneChannel])
        #expect(outcome.routes.map(\.route) == [.system, .microphone])
    }

    @Test("a failed system diarization keeps the transcript and warns once")
    func systemDiarizationFailureFallsBackWithWarning() async throws {
        let outcome = try await StereoRecordingFullPass.run(
            transcribe: { channel in Self.transcription(channel: channel) },
            diarize: { _ in throw NSError(domain: "stereo-full-pass", code: 1) },
            diarizeMicrophone: false,
            meetingStart: Self.meetingStart
        )

        #expect(outcome.transcript.contains("Others: hello from there"))
        #expect(outcome.warning != nil)
        #expect(outcome.routes.isEmpty)
    }

    @Test("each channel is transcribed exactly once")
    func transcribesEachChannelOnce() async throws {
        let channels = ChannelRecorder()
        _ = try await StereoRecordingFullPass.run(
            transcribe: { channel in
                await channels.record(channel)
                return SpeechTranscriptionResult(text: "", segments: [])
            },
            diarize: { _ -> (segments: [TimedSpeakerSegment], prints: [String: SpeakerPrint]) in
                (segments: [], prints: [:])
            },
            diarizeMicrophone: false,
            meetingStart: Self.meetingStart
        )

        let recorded = await channels.values
        #expect(recorded == [StereoRecordingFullPass.microphoneChannel,
                             StereoRecordingFullPass.systemChannel])
    }

    @Test("a saved capture reports the sides it holds")
    func channelCountReadsTheFile() throws {
        let stereo = try Self.write(channels: 2)
        let mono = try Self.write(channels: 1)
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("stereo-full-pass-missing-\(UUID().uuidString).wav")
        defer {
            try? FileManager.default.removeItem(at: stereo)
            try? FileManager.default.removeItem(at: mono)
        }

        #expect(StereoRecordingFullPass.channelCount(of: stereo) == 2)
        #expect(StereoRecordingFullPass.channelCount(of: mono) == 1)
        #expect(StereoRecordingFullPass.channelCount(of: missing) == 1)
    }

    @Test("a cancelled diarization is never swallowed as a missing one")
    func cancellationIsNotSwallowed() async {
        do {
            _ = try await StereoRecordingFullPass.run(
                transcribe: { _ in SpeechTranscriptionResult(text: "keep", segments: []) },
                diarize: { _ in throw CancellationError() },
                diarizeMicrophone: false,
                meetingStart: Self.meetingStart
            )
            Issue.record("Expected cancellation")
        } catch {
            #expect(error is CancellationError)
        }
    }

    /// A one-second 16 kHz WAV in the requested channel count, closed before the
    /// caller reads its format back.
    private static func write(channels: AVAudioChannelCount) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("stereo-full-pass-\(UUID().uuidString).wav")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: channels))
        do {
            let writer = try AVAudioFile(forWriting: url, settings: format.settings,
                                         commonFormat: .pcmFormatFloat32, interleaved: false)
            let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 16_000))
            buffer.frameLength = 16_000
            for channel in 0..<Int(channels) {
                buffer.floatChannelData![channel].initialize(repeating: 0, count: 16_000)
            }
            try writer.write(from: buffer)
        }
        return url
    }
}
