// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Recording Writer
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AudioToolbox
import AVFoundation
import Foundation
import os

// MARK: - 2. MEETING RECORDING RECOVERY REFERENCE
/// Local-only recovery metadata stored beside retained audio until database
/// finalization succeeds. No transcript or meeting title is duplicated here.
struct MeetingRecordingRecoveryReference: Codable {
    let meetingID: Int64
    let startTime: String
    let databasePath: String
    /// Older references omit this field and retain their original behavior.
    var pendingRetentionDecision: Bool? = nil

    init(meetingID: Int64, startTime: String, databasePath: String, pendingRetentionDecision: Bool? = nil) {
        self.meetingID = meetingID
        self.startTime = startTime
        self.databasePath = databasePath
        self.pendingRetentionDecision = pendingRetentionDecision
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        meetingID = try values.decode(Int64.self, forKey: .meetingID)
        startTime = try values.decode(String.self, forKey: .startTime)
        databasePath = try values.decode(String.self, forKey: .databasePath)
        if !values.contains(.pendingRetentionDecision) {
            pendingRetentionDecision = nil
        } else if try values.decodeNil(forKey: .pendingRetentionDecision) {
            pendingRetentionDecision = nil
        } else {
            // A malformed optional value must not discard recovery or silently
            // assume the user approved retention; ask for a decision again.
            pendingRetentionDecision = (try? values.decode(Bool.self, forKey: .pendingRetentionDecision)) ?? true
        }
    }

    static let suffix = ".recovery.json"

    static func url(for recording: URL) -> URL {
        URL(fileURLWithPath: recording.path + suffix)
    }

    func write(beside recording: URL) throws {
        try JSONEncoder().encode(self).write(to: Self.url(for: recording), options: .atomic)
    }
}

// MARK: - 3. MEETING RECORDING FILE FORMAT
enum MeetingRecordingFileFormat: String, CaseIterable, Sendable {
    case m4a
    case wav

    var displayName: String {
        switch self {
        case .m4a:
            return "M4A (AAC, smaller)"
        case .wav:
            return "WAV (lossless)"
        }
    }

    var fileExtension: String {
        switch self {
        case .m4a:
            return "m4a"
        case .wav:
            return "wav"
        }
    }

    static func resolved(_ rawValue: String) -> MeetingRecordingFileFormat {
        MeetingRecordingFileFormat(rawValue: rawValue) ?? .wav
    }
}

// MARK: - 4. MEETING RECORDING STOP RESULT
struct MeetingRecordingStopResult {
    let recordingURL: URL?
    let error: Error?
}

// MARK: - 5. MEETING RECORDING WRITER
final class MeetingRecordingWriter: FeedbackCaptureAudioWriting {
    private final class ExportSessionBox: @unchecked Sendable {
        let session: AVAssetExportSession

        init(_ session: AVAssetExportSession) {
            self.session = session
        }
    }

    private struct State {
        var fileHandle: FileHandle?
        var fileURL: URL?
        var bytesWritten: Int = 0
        var pendingMic: [Int16] = []
        var pendingSystem: [Int16] = []
        var firstFrame: Int64?
        var writeFailure: Error?
    }

    private let lock = OSAllocatedUnfairLock(initialState: State())
    private let synchronize: (FileHandle) throws -> Void
    /// Channel 0 is the microphone (local side), channel 1 the system audio (remote side), so each side is transcribed apart.
    private let channels: UInt16

    init(
        destination: URL? = nil,
        channels: UInt16 = 1,
        synchronize: @escaping (FileHandle) throws -> Void = { try $0.synchronize() }
    ) throws {
        self.channels = channels
        self.synchronize = synchronize
        let tempDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-meeting-recordings", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        let fileURL = destination ?? tempDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("wav")
        FileManager.default.createFile(atPath: fileURL.path, contents: nil)
        guard let fileHandle = FileHandle(forWritingAtPath: fileURL.path) else {
            throw NSError(
                domain: "MeetingRecordingWriter",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Could not open retained meeting recording file for writing."]
            )
        }
        try fileHandle.write(contentsOf: WavWriter.header(dataSize: 0, channels: channels))
        lock.withLock {
            $0 = State(fileHandle: fileHandle, fileURL: fileURL)
        }
    }

    /// Sets sample zero before feedback capture's first microphone block arrives.
    func setMicrophoneOrigin(at frame: Int64) {
        lock.withLock { state in
            guard state.firstFrame == nil, state.bytesWritten == 0 else { return }
            state.firstFrame = frame
        }
    }

    /// Incremental microphone-only path for feedback capture; retained meeting audio uses its own layout.
    func appendMicrophone(_ samples: [Int16], startFrame: Int64) throws {
        try lock.withLock { state in
            guard let handle = state.fileHandle else { throw ScreenVideoRecorder.error("Narration writer is closed") }
            if let failure = state.writeFailure { throw failure }
            guard !samples.isEmpty else { return }
            if state.firstFrame == nil { state.firstFrame = startFrame }
            let position = startFrame - state.firstFrame!
            let written = Int64(state.bytesWritten / 2)
            let overlap = Int(max(0, written - position))
            guard overlap < samples.count else { return }
            do {
                var gap = max(0, position - written)
                guard gap <= 16_000 * 600 else { throw ScreenVideoRecorder.error("Invalid narration clock gap") }
                while gap > 0 {
                    let count = Int(min(gap, 16_000))
                    try handle.write(contentsOf: Data(count: count * 2))
                    state.bytesWritten += count * 2; gap -= Int64(count)
                }
                let block = Array(samples.dropFirst(overlap))
                try block.withUnsafeBufferPointer { try handle.write(contentsOf: Data(buffer: $0)) }
                state.bytesWritten += block.count * 2
            } catch { state.writeFailure = error; throw error }
        }
    }

    func finishMicrophone() throws -> URL? {
        try lock.withLock { state in
            guard let result = closeFile(state: &state) else { return nil }
            if let failure = result.failure { throw failure }
            return result.bytes > 0 ? result.url : nil
        }
    }

    func appendMic(_ samples: [Int16]) {
        append(samples, toMic: true)
    }

    func appendSystem(_ samples: [Int16]) {
        append(samples, toMic: false)
    }

    func stopRecording() -> MeetingRecordingStopResult {
        lock.withLock { state in
            writeMixedSamples(state: &state, flushAll: true)
            let result = closeFile(state: &state)
            guard let result else { return MeetingRecordingStopResult(recordingURL: nil, error: nil) }
            if result.bytes == 0 {
                try? FileManager.default.removeItem(at: result.url)
                return MeetingRecordingStopResult(recordingURL: nil, error: result.failure)
            }
            return MeetingRecordingStopResult(recordingURL: result.url, error: result.failure)
        }
    }

    func stop() -> URL? {
        stopRecording().recordingURL
    }

    private func closeFile(state: inout State) -> (url: URL, bytes: Int, failure: Error?)? {
        guard let handle = state.fileHandle, let url = state.fileURL else { return nil }
        defer { state = State() }
        var failure: Error?
        do {
            try handle.seek(toOffset: 0)
            try handle.write(contentsOf: WavWriter.header(dataSize: UInt32(state.bytesWritten), channels: channels))
            try synchronize(handle)
        } catch {
            failure = error
        }
        do {
            try handle.close()
        } catch {
            failure = failure ?? error
        }
        return (url, state.bytesWritten, failure ?? state.writeFailure)
    }

    func markPauseBoundary() {
        lock.withLock { state in
            writeMixedSamples(state: &state, flushAll: true)
        }
    }

    func cancel() {
        let tempURL = lock.withLock { state -> URL? in
            state.fileHandle?.closeFile()
            let fileURL = state.fileURL
            state = State()
            return fileURL
        }
        if let tempURL {
            try? FileManager.default.removeItem(at: tempURL)
        }
    }

    static func persistTemporaryRecordingAsync(
        from tempURL: URL,
        meetingTitle: String,
        startedAt: Date,
        supportDirectory: URL,
        fileFormat: MeetingRecordingFileFormat = .m4a
    ) async throws -> URL {
        _ = try WavWriter.repairIncrementalWAV(at: tempURL)
        guard let source = try? AVAudioFile(forReading: tempURL),
              source.length > 0,
              source.fileFormat.streamDescription.pointee.mFormatID == kAudioFormatLinearPCM else {
            throw NSError(
                domain: "MeetingRecordingWriter",
                code: 4,
                userInfo: [NSLocalizedDescriptionKey: "Could not validate the retained meeting WAV file."]
            )
        }

        let recordingsDirectory = supportDirectory
            .appendingPathComponent("meeting-recordings", isDirectory: true)
        try FileManager.default.createDirectory(
            at: recordingsDirectory,
            withIntermediateDirectories: true
        )

        let destinationURL = recordingsDirectory.appendingPathComponent(
            "\(fileNamePrefix(for: startedAt, title: meetingTitle)).\(fileFormat.fileExtension)"
        )
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        switch fileFormat {
        case .m4a:
            do {
                try await transcodeWAVToM4AAsync(sourceURL: tempURL, destinationURL: destinationURL)
                try FileManager.default.removeItem(at: tempURL)
            } catch {
                try? FileManager.default.removeItem(at: destinationURL)
                throw error
            }
        case .wav:
            try FileManager.default.moveItem(at: tempURL, to: destinationURL)
        }
        return destinationURL
    }

    private func append(_ samples: [Int16], toMic: Bool) {
        guard !samples.isEmpty else { return }
        lock.withLock { state in
            if toMic {
                state.pendingMic.append(contentsOf: samples)
            } else {
                state.pendingSystem.append(contentsOf: samples)
            }
            writeMixedSamples(state: &state, flushAll: false)
        }
    }

    private func writeMixedSamples(state: inout State, flushAll: Bool) {
        let availableCount = flushAll
            ? max(state.pendingMic.count, state.pendingSystem.count)
            : min(state.pendingMic.count, state.pendingSystem.count)
        guard availableCount > 0 else { return }

        // Two channels keep the local and remote sides apart, so each can be
        // transcribed and labelled on its own; one channel keeps the averaged mix.
        let pcmData: Data
        if channels == 2 {
            var interleaved = [Int16]()
            interleaved.reserveCapacity(availableCount * 2)
            for index in 0..<availableCount {
                interleaved.append(index < state.pendingMic.count ? state.pendingMic[index] : 0)
                interleaved.append(index < state.pendingSystem.count ? state.pendingSystem[index] : 0)
            }
            pcmData = interleaved.withUnsafeBufferPointer { Data(buffer: $0) }
        } else {
            let mixedSamples = Self.mix(
                mic: Array(state.pendingMic.prefix(availableCount)),
                system: Array(state.pendingSystem.prefix(availableCount))
            )
            pcmData = mixedSamples.withUnsafeBufferPointer { Data(buffer: $0) }
        }
        state.pendingMic.removeFirst(min(availableCount, state.pendingMic.count))
        state.pendingSystem.removeFirst(min(availableCount, state.pendingSystem.count))

        state.fileHandle?.write(pcmData)
        state.bytesWritten += pcmData.count
    }

    private static func fileNamePrefix(for date: Date, title: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        let timestamp = formatter.string(from: date)

        let allowed = CharacterSet.alphanumerics.union(.whitespaces)
        let normalized = title.unicodeScalars.map { allowed.contains($0) ? String($0) : " " }.joined()
        let slug = normalized
            .split(whereSeparator: \.isWhitespace)
            .prefix(6)
            .joined(separator: "-")
            .lowercased()

        return slug.isEmpty ? timestamp : "\(timestamp)-\(slug)"
    }

    private static func mix(mic: [Int16], system: [Int16]) -> [Int16] {
        let maxCount = max(mic.count, system.count)
        var output = [Int16]()
        output.reserveCapacity(maxCount)

        for index in 0..<maxCount {
            let hasMic = index < mic.count
            let hasSystem = index < system.count
            let micValue = hasMic ? Int(mic[index]) : 0
            let systemValue = hasSystem ? Int(system[index]) : 0
            let contributors = (hasMic ? 1 : 0) + (hasSystem ? 1 : 0)
            let averaged = contributors == 0 ? 0 : (micValue + systemValue) / contributors
            output.append(Int16(clamping: averaged))
        }

        return output
    }

    /// The Apple preset produced 11 to 24 kbps files, too thin for reliable
    /// transcription, and the encoder caps 16 kHz AAC at 48 kbps per channel.
    static let targetAACBitRatePerChannel = 64_000

    /// The encoder accepts only its listed rates, so the target is a ceiling:
    /// the highest listed rate at or below it keeps the recording decodable.
    static func aacBitRate(channels: Int, applicable: [Int]) -> Int? {
        let target = targetAACBitRatePerChannel * channels
        let positive = applicable.filter { $0 > 0 }
        if let highest = positive.filter({ $0 <= target }).max() {
            return highest
        }
        return positive.min()
    }

    /// Asks the encoder itself for the rates this format accepts, so the writer
    /// never requests a rate the encoder rejects.
    static func applicableAACBitRates(channels: Int, sampleRate: Double) -> [Int] {
        var sourceFormat = AudioStreamBasicDescription(
            mSampleRate: sampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked,
            mBytesPerPacket: 4 * UInt32(channels),
            mFramesPerPacket: 1,
            mBytesPerFrame: 4 * UInt32(channels),
            mChannelsPerFrame: UInt32(channels),
            mBitsPerChannel: 32,
            mReserved: 0
        )
        var destinationFormat = AudioStreamBasicDescription(
            mSampleRate: sampleRate,
            mFormatID: kAudioFormatMPEG4AAC,
            mFormatFlags: 0,
            mBytesPerPacket: 0,
            mFramesPerPacket: 1024,
            mBytesPerFrame: 0,
            mChannelsPerFrame: UInt32(channels),
            mBitsPerChannel: 0,
            mReserved: 0
        )
        var audioConverter: AudioConverterRef?
        guard AudioConverterNew(&sourceFormat, &destinationFormat, &audioConverter) == noErr,
              let audioConverter else {
            return []
        }
        defer { AudioConverterDispose(audioConverter) }

        var size: UInt32 = 0
        guard AudioConverterGetPropertyInfo(
            audioConverter,
            kAudioConverterApplicableEncodeBitRates,
            &size,
            nil
        ) == noErr, size > 0 else {
            return []
        }
        let capacity = Int(size) / MemoryLayout<AudioValueRange>.size
        guard capacity > 0 else { return [] }
        var ranges = [AudioValueRange](repeating: AudioValueRange(mMinimum: 0, mMaximum: 0), count: capacity)
        let status = ranges.withUnsafeMutableBytes { buffer in
            AudioConverterGetProperty(
                audioConverter,
                kAudioConverterApplicableEncodeBitRates,
                &size,
                buffer.baseAddress!
            )
        }
        guard status == noErr else { return [] }

        var rates = [Int]()
        rates.reserveCapacity(capacity)
        for index in 0..<min(capacity, Int(size) / MemoryLayout<AudioValueRange>.size) {
            let maximum = Int(ranges[index].mMaximum)
            if maximum > 0 {
                rates.append(maximum)
            }
        }
        return rates.sorted()
    }

    private static func transcodeWAVToM4AAsync(sourceURL: URL, destinationURL: URL) async throws {
        do {
            try await writeExplicitAACAsync(sourceURL: sourceURL, destinationURL: destinationURL)
        } catch {
            // A meeting recording must never be lost, so a rejected explicit
            // encode falls back to the preset export that always produced a file.
            fputs("[meeting-recording] explicit AAC encode failed, using the preset export: \(error.localizedDescription)\n", stderr)
            try? FileManager.default.removeItem(at: destinationURL)
            try await transcodeWithPresetAsync(sourceURL: sourceURL, destinationURL: destinationURL)
        }
    }

    /// Encodes away from the caller's actor, so a long meeting never blocks UI work.
    private static func writeExplicitAACAsync(sourceURL: URL, destinationURL: URL) async throws {
        try await Task.detached(priority: .utility) {
            try writeExplicitAAC(sourceURL: sourceURL, destinationURL: destinationURL)
        }.value
    }

    private static func writeExplicitAAC(sourceURL: URL, destinationURL: URL) throws {
        let source = try AVAudioFile(forReading: sourceURL)
        let sampleRate = source.processingFormat.sampleRate
        let channels = Int(source.processingFormat.channelCount)
        let applicable = applicableAACBitRates(channels: channels, sampleRate: sampleRate)
        guard let bitRate = aacBitRate(channels: channels, applicable: applicable) else {
            throw NSError(
                domain: "MeetingRecordingWriter",
                code: 5,
                userInfo: [NSLocalizedDescriptionKey: "No AAC bit rate is available for the meeting recording encoder."]
            )
        }
        try writeAACBuffers(
            source: source,
            destinationURL: destinationURL,
            settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: sampleRate,
                AVNumberOfChannelsKey: channels,
                AVEncoderBitRateKey: bitRate
            ]
        )
    }

    /// The destination file is released at the end of this call, which finalizes
    /// it before the caller opens the result.
    private static func writeAACBuffers(
        source: AVAudioFile,
        destinationURL: URL,
        settings: [String: Any]
    ) throws {
        let destination = try AVAudioFile(
            forWriting: destinationURL,
            settings: settings,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: source.processingFormat,
            frameCapacity: 32_768
        ) else {
            throw NSError(
                domain: "MeetingRecordingWriter",
                code: 6,
                userInfo: [NSLocalizedDescriptionKey: "Could not allocate a meeting recording encode buffer."]
            )
        }
        while source.framePosition < source.length {
            // Reading past the end throws instead of returning an empty buffer,
            // so the last read stops exactly at the final frame.
            let remaining = source.length - source.framePosition
            let frameCount = AVAudioFrameCount(min(Int64(buffer.frameCapacity), remaining))
            try source.read(into: buffer, frameCount: frameCount)
            guard buffer.frameLength > 0 else { break }
            try destination.write(from: buffer)
        }
    }

    private static func transcodeWithPresetAsync(sourceURL: URL, destinationURL: URL) async throws {
        let asset = AVURLAsset(url: sourceURL)
        guard let exportSession = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetAppleM4A
        ) else {
            throw NSError(
                domain: "MeetingRecordingWriter",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Could not create M4A export session for meeting recording."]
            )
        }

        exportSession.outputURL = destinationURL
        exportSession.outputFileType = .m4a
        let exportSessionBox = ExportSessionBox(exportSession)

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            exportSessionBox.session.exportAsynchronously {
                guard exportSessionBox.session.status == .completed else {
                    continuation.resume(throwing: exportSessionBox.session.error ?? NSError(
                        domain: "MeetingRecordingWriter",
                        code: 3,
                        userInfo: [NSLocalizedDescriptionKey: "Could not export meeting recording as M4A."]
                    ))
                    return
                }
                continuation.resume(returning: ())
            }
        }
    }

}
