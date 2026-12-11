// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Recording Transcriber
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AVFoundation
import FluidAudio
import Foundation
import MuesliCore

// MARK: - 2. RECORDING AUDIO WINDOW READER
/// Disk-backed reader for URL-based ASR. Only one window exists
/// at a time; the caller must finish inference before requesting the next one.
/// Chunks are written as mono because saved captures can carry microphone and
/// system audio on separate channels.
final class RecordingAudioWindowReader {
    struct Window {
        let url: URL
        let start: Double
        let end: Double
        let fraction: Double
    }

    private let file: AVAudioFile
    private let directory: URL
    private let capacity: AVAudioFrameCount
    private let overlap: AVAudioFramePosition
    private var finished = false
    private let quietCuts: Bool
    private let minimumSeconds: Double
    private let channel: Int?
    private let mono: AVAudioFormat

    init(url: URL, seconds: Double, overlapSeconds: Double, quietCuts: Bool = false,
         minimumSeconds: Double = 0, channel: Int? = nil) throws {
        self.minimumSeconds = minimumSeconds
        self.quietCuts = quietCuts
        self.channel = channel
        file = try AVAudioFile(forReading: url)
        let rate = file.processingFormat.sampleRate
        guard rate.isFinite, rate > 0, file.length > 0,
              seconds.isFinite, overlapSeconds.isFinite,
              seconds > 0, overlapSeconds >= 0, overlapSeconds < seconds,
              rate * seconds >= 1, rate * seconds < Double(UInt32.max) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        capacity = AVAudioFrameCount(rate * seconds)
        overlap = AVAudioFramePosition(rate * overlapSeconds)
        mono = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-replay-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    func close() { try? FileManager.default.removeItem(at: directory) }
    deinit { close() }

    /// Saved captures can carry the microphone and system audio on separate
    /// channels. Speech backends expect one channel, so chunks are written and
    /// probed as mono; an explicit channel narrows one voice instead of mixing
    /// two simultaneous speakers into one stream.
    private func monoBuffer(from buffer: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer {
        let channelCount = Int(buffer.format.channelCount)
        guard buffer.frameLength > 0, channelCount > 0,
              let source = buffer.floatChannelData,
              let output = AVAudioPCMBuffer(pcmFormat: mono, frameCapacity: buffer.frameLength),
              let destination = output.floatChannelData?[0] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        output.frameLength = buffer.frameLength
        let frames = Int(buffer.frameLength)
        if channelCount == 1 {
            destination.update(from: source[0], count: frames)
        } else if let channel, channel < channelCount {
            destination.update(from: source[channel], count: frames)
        } else {
            for frame in 0..<frames {
                var sum: Float = 0
                for index in 0..<channelCount { sum += source[index][frame] }
                destination[frame] = sum / Float(channelCount)
            }
        }
        return output
    }

    func next() throws -> Window? {
        try Task.checkCancellation()
        guard !finished else { return nil }
        let start = file.framePosition
        let rate = file.processingFormat.sampleRate
        var count = AVAudioFrameCount(min(AVAudioFramePosition(capacity), file.length - start))
        if quietCuts, count == capacity, start + Int64(count) < file.length {
            guard let probe = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: count) else {
                throw CocoaError(.fileReadTooLarge)
            }
            var samples: [Float] = []
            while samples.count < Int(count) {
                try Task.checkCancellation()
                try file.read(into: probe, frameCount: count - AVAudioFrameCount(samples.count))
                let probeMono = try monoBuffer(from: probe)
                guard let sample = probeMono.floatChannelData?[0] else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                samples.append(contentsOf: UnsafeBufferPointer(start: sample, count: Int(probeMono.frameLength)))
            }
            count = AVAudioFrameCount(FeedbackCaptureTranscript.quietCut(samples: samples, sampleRate: rate))
            file.framePosition = start
        }
        let url = directory.appendingPathComponent("chunk.wav")
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        try autoreleasepool {
            guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: count) else {
                throw CocoaError(.fileReadTooLarge)
            }
            let writer = try AVAudioFile(forWriting: url, settings: mono.settings)
            // AVAudioFile can return a short read before EOF (including WAV).
            // Fill this window without accumulating another PCM buffer or
            // accidentally turning the final decoder tail into a tiny ASR chunk.
            var remaining = count
            while remaining > 0 {
                try Task.checkCancellation()
                try file.read(into: buffer, frameCount: remaining)
                guard buffer.frameLength > 0 else { throw CocoaError(.fileReadCorruptFile) }
                try writer.write(from: try monoBuffer(from: buffer))
                remaining -= buffer.frameLength
            }
            // Padding is decoder-only: source positions and capture bounds stay real.
            let padding = max(0, Int(rate * minimumSeconds) - Int(count))
            if padding > 0 {
                guard let silence = AVAudioPCMBuffer(pcmFormat: mono,
                    frameCapacity: AVAudioFrameCount(padding)) else { throw CocoaError(.fileReadTooLarge) }
                silence.frameLength = silence.frameCapacity
                for buffer in UnsafeMutableAudioBufferListPointer(silence.mutableAudioBufferList) {
                    if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
                }
                try writer.write(from: silence)
            }
        }
        let end = file.framePosition
        finished = end == file.length
        if !finished { file.framePosition = max(start + 1, end - overlap) }
        return Window(url: url, start: Double(start) / rate, end: Double(end) / rate,
                      fraction: Double(end) / Double(file.length))
    }
}

// MARK: - 3. DIARIZATION PCM WINDOW READER
/// Direct PCM reader for diarization. Holds at most one source-format window
/// plus a small decode buffer; never writes intermediate audio files.
final class DiarizationPCMWindowReader {
    struct Window {
        let samples: [Float]
        let start: Double
        let end: Double
        let fraction: Double
    }

    private let file: AVAudioFile
    private let buffer: AVAudioPCMBuffer
    private let scratch: AVAudioPCMBuffer
    private let channel: Int?
    private let converter = AudioConverter()

    init(url: URL, seconds: Double = RecordedAudioDiarizationSession.windowSeconds,
         channel: Int? = nil) throws {
        self.channel = channel
        file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatFloat32, interleaved: false)
        let format = file.processingFormat
        let frames = format.sampleRate * seconds
        guard file.length > 0, frames.isFinite, frames >= 1,
              seconds > 0, seconds <= RecordedAudioDiarizationSession.windowSeconds,
              frames < Double(UInt32.max),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let scratch = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 4096) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.buffer = buffer
        self.scratch = scratch
    }

    func next() throws -> Window? {
        try Task.checkCancellation()
        guard file.framePosition < file.length else { return nil }
        let start = file.framePosition
        let count = AVAudioFrameCount(min(AVAudioFramePosition(buffer.frameCapacity), file.length - start))
        buffer.frameLength = 0
        while buffer.frameLength < count {
            try Task.checkCancellation()
            try file.read(into: scratch, frameCount: min(scratch.frameCapacity, count - buffer.frameLength))
            guard scratch.frameLength > 0,
                  let source = scratch.floatChannelData,
                  let destination = buffer.floatChannelData else {
                throw CocoaError(.fileReadCorruptFile)
            }
            for channel in 0..<Int(buffer.format.channelCount) {
                destination[channel].advanced(by: Int(buffer.frameLength))
                    .update(from: source[channel], count: Int(scratch.frameLength))
            }
            buffer.frameLength += scratch.frameLength
        }
        // FluidAudio directly extracts 16 kHz mono Float32; other input formats
        // convert only this bounded window, not the entire recording.
        let input: AVAudioPCMBuffer
        let channelCount = Int(buffer.format.channelCount)
        if channelCount > 1 {
            // FluidAudio's converter never sets `downmix`, so a two-channel buffer
            // reaches it as its first channel only. Narrow to the chosen channel,
            // or average all of them, before resampling.
            guard let monoFormat = AVAudioFormat(standardFormatWithSampleRate: buffer.format.sampleRate,
                                                 channels: 1),
                  let mono = AVAudioPCMBuffer(pcmFormat: monoFormat, frameCapacity: buffer.frameLength),
                  let source = buffer.floatChannelData,
                  let destination = mono.floatChannelData?[0] else {
                throw CocoaError(.fileReadCorruptFile)
            }
            mono.frameLength = buffer.frameLength
            let frames = Int(buffer.frameLength)
            if let channel, channel < channelCount {
                destination.update(from: source[channel], count: frames)
            } else {
                for frame in 0..<frames {
                    var sum: Float = 0
                    for index in 0..<channelCount { sum += source[index][frame] }
                    destination[frame] = sum / Float(channelCount)
                }
            }
            input = mono
        } else {
            input = buffer
        }
        let samples = try converter.resampleBuffer(input)
        let end = file.framePosition
        let rate = file.processingFormat.sampleRate
        return Window(samples: samples, start: Double(start) / rate,
                      end: Double(end) / rate, fraction: Double(end) / Double(file.length))
    }
}

// MARK: - 4. RECORDED AUDIO DIARIZATION SESSION
/// Reuses the loaded models, but never shares speaker identities across jobs.
/// PCM is bounded to the model's native ten-second window; only lightweight
/// speaker/timing output grows with the transcript, not audio or embeddings.
final class RecordedAudioDiarizationSession {
    static let windowSeconds: Double = 10
    static let maximumSpeakers = 128
    private let manager: DiarizerManager
    private var speakers: SpeakerManager
    private var printAccumulator = SpeakerPrintAccumulator()

    init(manager: DiarizerManager) {
        self.manager = manager
        speakers = manager.speakerManager
        speakers.reset()
    }

    func process(_ window: DiarizationPCMWindowReader.Window) throws -> [TimedSpeakerSegment] {
        try Task.checkCancellation()
        return try autoreleasepool {
            let result = try withSpeakerState { model in
                try model.performCompleteDiarization(window.samples, sampleRate: 16_000, atTime: window.start)
            }
            printAccumulator.add(result.segments, windowStart: window.start, windowEnd: window.end)
            return Self.clippedSegments(result.segments, start: window.start, end: window.end)
        }
    }

    /// One normalized voice centroid per raw speaker id across every processed window.
    func speakerPrints() -> [String: SpeakerPrint] {
        printAccumulator.prints()
    }

    func withSpeakerState<T>(_ infer: (DiarizerManager) throws -> T) throws -> T {
        // No await while swapping the model's speaker state. The coordinator
        // serializes inference; restore even on cancellation/model/limit failure.
        try Task.checkCancellation()
        let previous = manager.speakerManager
        manager.speakerManager = speakers
        defer { manager.speakerManager = previous }
        let result = try infer(manager)
        try Task.checkCancellation()
        try Self.validateSpeakerCount(manager.speakerManager.speakerCount)
        speakers = manager.speakerManager
        return result
    }

    static func validateSpeakerCount(_ count: Int) throws {
        // Fail explicitly rather than merging unrelated voices or allowing a
        // noisy recording to grow the embedding database indefinitely. FluidAudio
        // already limits each speaker's raw embedding history to 50 entries.
        guard count <= maximumSpeakers else {
            throw DiarizerError.processingFailed("Speaker tracking exceeded its safety limit.")
        }
    }

    static func clippedSegments(_ segments: [TimedSpeakerSegment], start: Double, end: Double) -> [TimedSpeakerSegment] {
        segments.compactMap { segment in
            let lower = max(Float(start), segment.startTimeSeconds)
            let upper = min(Float(end), segment.endTimeSeconds)
            guard !segment.speakerId.isEmpty, lower.isFinite, upper.isFinite, upper > lower else { return nil }
            return TimedSpeakerSegment(speakerId: segment.speakerId, embedding: [],
                                       startTimeSeconds: lower, endTimeSeconds: upper,
                                       qualityScore: segment.qualityScore)
        }
    }
}

// MARK: - 5. MEETING RECORDING TRANSCRIBER
/// Reads only one bounded window at a time. Awaiting inference before the next
/// read provides backpressure even when decoding is much faster than ASR.
actor MeetingRecordingTranscriber {
    static let windowSeconds: Double = 5
    static let overlapSeconds: Double = 0.4

    func transcribe(
        url: URL,
        channel: Int? = nil,
        infer: @Sendable (URL) async throws -> SpeechTranscriptionResult,
        progress: @Sendable (Double, String) async -> Void
    ) async throws -> SpeechTranscriptionResult {
        let reader = try RecordingAudioWindowReader(url: url, seconds: Self.windowSeconds,
                                                    overlapSeconds: Self.overlapSeconds, channel: channel)
        defer { reader.close() }
        var transcript = ""
        var previousWindowText = ""
        var segments: [SpeechSegment] = []
        while let window = try reader.next() {
            let result = try await infer(window.url)
            try Task.checkCancellation()
            let addition = Self.removingOverlap(previous: previousWindowText, next: result.text)
            // A silent window breaks the shared-word boundary. Never match text
            // from an earlier, non-overlapping speech region.
            previousWindowText = String(result.text.suffix(400))
            if !addition.isEmpty {
                transcript += transcript.isEmpty ? addition : " " + addition
                segments.append(SpeechSegment(start: window.start, end: window.end, text: addition))
            }
            try FileManager.default.removeItem(at: window.url)
            await progress(window.fraction, String(transcript.suffix(2_000)))
        }
        return SpeechTranscriptionResult(text: transcript, segments: segments)
    }

    /// Only reconcile the short shared boundary; never deduplicate the body of a chunk.
    static func removingOverlap(previous: String, next: String) -> String {
        let old = previous.suffix(400).split(whereSeparator: \.isWhitespace)
        let new = next.split(whereSeparator: \.isWhitespace)
        func key(_ word: Substring) -> String {
            word.lowercased().trimmingCharacters(in: .punctuationCharacters)
        }
        let limit = min(8, old.count, new.count)
        if limit > 0 {
            for count in stride(from: limit, through: 1, by: -1) {
                if old.suffix(count).map(key) == new.prefix(count).map(key) {
                    return new.dropFirst(count).joined(separator: " ")
                }
            }
        }
        return next.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - 6. MEETING RETRANSCRIPTION PROGRESS
struct MeetingRetranscriptionProgress: Equatable {
    enum Phase: Equatable { case preparing, transcribing, diarizing, summarizing, completed, cancelled, failed }
    var phase: Phase = .preparing
    var fraction: Double = 0
    var preview: String = ""
    var message: String = "Preparing model…"
    var warning: String?
    var isRunning: Bool { phase == .preparing || phase == .transcribing || phase == .diarizing || phase == .summarizing }
}

// MARK: - 7. RECORDED TRANSCRIPT DIARIZATION
enum RecordedTranscriptDiarization {
    struct Outcome: Sendable {
        let transcript: String
        let warning: String?
    }

    /// Speaker identification enriches a successful ASR result; it must not
    /// prevent recovery. Cancellation is never treated as a successful fallback.
    static func apply(
        to transcription: SpeechTranscriptionResult,
        identify: @Sendable () async throws -> [TimedSpeakerSegment]
    ) async throws -> Outcome {
        try Task.checkCancellation()
        do {
            let segments = try await identify()
            try Task.checkCancellation()
            let text = AudioFileImportController.formatTranscriptWithSpeakers(
                transcription: transcription, diarizationSegments: segments,
                meetingStart: AudioFileImportController.importedTranscriptTimelineStart()
            )
            return Outcome(transcript: text, warning: nil)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // Backends may report cancellation as an ordinary model/network error.
            try Task.checkCancellation()
            fputs("[retranscription] speaker identification unavailable; keeping ASR transcript: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            return Outcome(
                transcript: transcription.text.trimmingCharacters(in: .whitespacesAndNewlines),
                warning: "Speaker identification failed. Transcription continued without speaker labels."
            )
        }
    }
}
