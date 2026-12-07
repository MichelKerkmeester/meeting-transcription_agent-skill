// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Session Diagnostics Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("MeetingSessionDiagnostics")
struct MeetingSessionDiagnosticsTests {

    @Test("WAV measurement reads data chunk after metadata chunks")
    func wavMeasurementReadsDataChunkAfterMetadataChunks() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-diagnostics-\(UUID().uuidString)")
            .appendingPathExtension("wav")
        defer { try? FileManager.default.removeItem(at: url) }

        let samples: [Int16] = [0, 16_384, -16_384, 0]
        var data = Data()
        let dataByteCount = UInt32(samples.count * MemoryLayout<Int16>.size)
        let listPayload = Data("test".utf8)
        let riffSize = UInt32(4 + 8 + 16 + 8 + listPayload.count + 8 + Int(dataByteCount))

        data.append(contentsOf: "RIFF".utf8)
        data.append(contentsOf: withUnsafeBytes(of: riffSize.littleEndian) { Array($0) })
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        data.append(contentsOf: withUnsafeBytes(of: UInt32(16).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: UInt16(1).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: UInt32(16_000).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: UInt32(32_000).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: UInt16(2).littleEndian) { Array($0) })
        data.append(contentsOf: withUnsafeBytes(of: UInt16(16).littleEndian) { Array($0) })
        data.append(contentsOf: "LIST".utf8)
        data.append(contentsOf: withUnsafeBytes(of: UInt32(listPayload.count).littleEndian) { Array($0) })
        data.append(listPayload)
        data.append(contentsOf: "data".utf8)
        data.append(contentsOf: withUnsafeBytes(of: dataByteCount.littleEndian) { Array($0) })
        samples.withUnsafeBufferPointer { data.append(Data(buffer: $0)) }
        try data.write(to: url)

        let stats = try #require(MeetingSessionDiagnostics.measureInt16Wav(at: url))

        #expect(stats.sampleCount == samples.count)
        #expect(stats.zeroSampleCount == 2)
        #expect(abs(stats.peak - 0.5) < 0.001)
    }

    @Test("system diarization failure is recorded without the diagnostics flag")
    func systemDiarizationFailureIsRecordedWithoutDiagnosticsFlag() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-diarization-failure-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let error = NSError(domain: "DiarizationTest", code: 7)
        MeetingSessionDiagnostics.recordSystemDiarizationFailure(
            error,
            directory: folder,
            now: Date(timeIntervalSince1970: 0)
        )

        let logURL = folder.appendingPathComponent(MeetingSessionDiagnostics.systemDiarizationFailureLogName)
        let contents = try String(contentsOf: logURL, encoding: .utf8)
        var lines = contents.components(separatedBy: "\n")
        if lines.last == "" {
            lines.removeLast()
        }

        #expect(lines.count == 1)
        let expected = "[1970-01-01T00:00:00Z] system diarization failed: \(ContentPrivacy.shared.logDescription(error))"
        #expect(lines.first == expected)

        let flagURL = folder.appendingPathComponent("MeetingDiagnostics.enabled")
        #expect(FileManager.default.fileExists(atPath: flagURL.path) == false)
    }

    @Test("system diarization failures append in call order")
    func systemDiarizationFailuresAppend() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-diarization-failure-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let firstError = NSError(domain: "DiarizationTest", code: 7)
        let secondError = NSError(domain: "DiarizationTest", code: 8)
        MeetingSessionDiagnostics.recordSystemDiarizationFailure(
            firstError,
            directory: folder,
            now: Date(timeIntervalSince1970: 0)
        )
        MeetingSessionDiagnostics.recordSystemDiarizationFailure(
            secondError,
            directory: folder,
            now: Date(timeIntervalSince1970: 60)
        )

        let logURL = folder.appendingPathComponent(MeetingSessionDiagnostics.systemDiarizationFailureLogName)
        let contents = try String(contentsOf: logURL, encoding: .utf8)
        var lines = contents.components(separatedBy: "\n")
        if lines.last == "" {
            lines.removeLast()
        }

        #expect(lines.count == 2)
        let first = try #require(lines.first)
        let second = try #require(lines.dropFirst().first)
        #expect(first.hasSuffix(ContentPrivacy.shared.logDescription(firstError)))
        #expect(second.hasSuffix(ContentPrivacy.shared.logDescription(secondError)))
        #expect(second.hasPrefix("[1970-01-01T00:01:00Z]"))
    }

    @Test("system diarization failure record never throws")
    func systemDiarizationFailureRecordNeverThrows() throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-diarization-failure-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let blockingFile = folder.appendingPathComponent("not-a-directory")
        try Data("blocking file".utf8).write(to: blockingFile)

        let logDirectory = blockingFile.appendingPathComponent("logs", isDirectory: true)
        MeetingSessionDiagnostics.recordSystemDiarizationFailure(
            NSError(domain: "DiarizationTest", code: 9),
            directory: logDirectory,
            now: Date(timeIntervalSince1970: 0)
        )

        let logURL = logDirectory.appendingPathComponent(MeetingSessionDiagnostics.systemDiarizationFailureLogName)
        #expect(FileManager.default.fileExists(atPath: logURL.path) == false)
    }

    @Test("system diarization failure with a newline in its description stays one log line")
    func systemDiarizationFailureWithNewlineStaysOneLine() throws {
        struct MultilineDiarizationError: Error, CustomStringConvertible {
            let description = "first line\nsecond line\r\nthird line"
        }

        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("meeting-diarization-failure-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        MeetingSessionDiagnostics.recordSystemDiarizationFailure(
            MultilineDiarizationError(),
            directory: folder,
            now: Date(timeIntervalSince1970: 0)
        )
        MeetingSessionDiagnostics.recordSystemDiarizationFailure(
            MultilineDiarizationError(),
            directory: folder,
            now: Date(timeIntervalSince1970: 0)
        )

        let logURL = folder.appendingPathComponent(MeetingSessionDiagnostics.systemDiarizationFailureLogName)
        let contents = try String(contentsOf: logURL, encoding: .utf8)

        #expect(contents.filter { $0 == "\n" }.count == 2)
        #expect(contents.contains("\r") == false)

        let lines = contents.components(separatedBy: "\n").filter { $0.isEmpty == false }
        #expect(lines.count == 2)
        for line in lines {
            #expect(line.hasPrefix("[1970-01-01T00:00:00Z] system diarization failed: first line"))
        }
    }
}
