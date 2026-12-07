// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Markdown Auto Exporter Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import PDFKit
import Testing
import MuesliCore
@testable import MuesliNativeApp

@Suite("MeetingMarkdownAutoExporter")
struct MeetingMarkdownAutoExporterTests {

    @Test("disabled config writes nothing")
    func disabledIsNoOp() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = false
        config.autoExportMarkdownFolderPath = destination.path

        exporter.exportIfConfigured(meeting: makeMeeting(), config: config)

        #expect(FileManager.default.fileExists(atPath: exporter.logURL.path) == false)
        #expect(try FileManager.default.contentsOfDirectory(atPath: destination.path).isEmpty)
    }

    @Test("empty folder path logs skipped and writes nothing")
    func emptyFolderLogsSkipped() async throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = "   "

        let result = await exporter.performExport(meeting: makeMeeting(), config: config)
        exporter.waitForPendingLogWrites()

        #expect(result == nil)
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.contains("no destination folder configured"))
    }

    @Test("relative folder path is rejected")
    func relativePathRejected() async throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = "relative/notes"

        let result = await exporter.performExport(meeting: makeMeeting(), config: config)
        exporter.waitForPendingLogWrites()

        #expect(result == nil)
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.contains("must be an absolute path"))
    }

    @Test("writes notes markdown file to destination folder")
    func writesNotesFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let url = await exporter.performExport(meeting: makeMeeting(), config: config)?.first

        let written = try #require(url)
        #expect(written.pathExtension == "md")
        let contents = try String(contentsOf: written, encoding: .utf8)
        #expect(contents.contains("# Weekly Standup"))
        #expect(contents.contains("## Key Points"))
        #expect(contents.contains("Ship export feature"))
        #expect(contents.hasSuffix(MeetingExportBranding.markdownFooter))
    }

    @Test("filename includes date prefix and -notes suffix")
    func filenameHasDatePrefix() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let url = try #require(await exporter.performExport(meeting: makeMeeting(), config: config)?.first)

        #expect(url.lastPathComponent == "2026-04-14-weekly-standup-notes.md")
    }

    @Test("transcript content option exports raw transcript")
    func transcriptContentOption() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportMarkdownContent = MeetingExportContent.transcript.rawValue

        let url = try #require(await exporter.performExport(meeting: makeMeeting(), config: config)?.first)

        #expect(url.lastPathComponent.hasSuffix("-transcript.md"))
        let contents = try String(contentsOf: url, encoding: .utf8)
        #expect(contents.contains("## Raw Transcript"))
        #expect(contents.contains("Hello everyone"))
    }

    @Test("repeated exports of one meeting replace its file, another meeting appends numeric suffix")
    func collisionAppendsSuffix() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)
        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(first.path == second.path)
        let entriesAfterReplace = try FileManager.default.contentsOfDirectory(atPath: destination.path)
        #expect(entriesAfterReplace.count == 1)
        let replacedContents = try String(contentsOf: second, encoding: .utf8)
        #expect(replacedContents.contains("Second notes"))

        let other = try #require(await exporter.performExport(meeting: makeMeeting(id: 2), config: config)?.first)
        #expect(other.lastPathComponent == "2026-04-14-weekly-standup-notes-2.md")
        let entriesAfterOtherMeeting = try FileManager.default.contentsOfDirectory(atPath: destination.path)
        #expect(entriesAfterOtherMeeting.count == 2)
    }

    @Test("concurrent exports reserve distinct destinations")
    func concurrentExportsReserveDistinctDestinations() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let target = exporter
        let settings = config
        let urls = await withTaskGroup(of: URL?.self) { group in
            for id in Int64(1)...Int64(8) {
                group.addTask {
                    await target.performExport(meeting: makeMeeting(id: id), config: settings)?.first
                }
            }

            var results: [URL] = []
            for await url in group {
                if let url { results.append(url) }
            }
            return results
        }

        #expect(urls.count == 8)
        #expect(Set(urls.map(\.lastPathComponent)).count == 8)

        let repeated = await withTaskGroup(of: URL?.self) { group in
            for _ in 0..<8 {
                group.addTask {
                    await target.performExport(meeting: makeMeeting(id: 1), config: settings)?.first
                }
            }

            var results: [URL] = []
            for await url in group {
                if let url { results.append(url) }
            }
            return results
        }

        #expect(repeated.count == 8)
        let entries = try FileManager.default.contentsOfDirectory(atPath: destination.path)
        #expect(entries.count == 8)
    }

    @Test("second export of the same meeting replaces its file")
    func secondExportOfSameMeetingReplacesFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )
        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(first.path == second.path)
        let entries = try FileManager.default.contentsOfDirectory(atPath: destination.path)
        #expect(entries.count == 1)
        let contents = try String(contentsOf: second, encoding: .utf8)
        #expect(contents.contains("Second notes"))
        #expect(contents.contains("First notes") == false)
    }

    @Test("different meetings with the same title never overwrite each other")
    func differentMeetingsNeverOverwrite() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let firstA = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- A first"),
                config: config
            )?.first
        )
        let firstB = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 2, formattedNotes: "## Key Points\n\n- B notes"),
                config: config
            )?.first
        )
        let bContents = try Data(contentsOf: firstB)

        let secondA = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- A second"),
                config: config
            )?.first
        )

        #expect(secondA.path == firstA.path)
        #expect(firstB.path != firstA.path)
        #expect(try entryNames(in: destination).count == 2)
        #expect(try String(contentsOf: firstA, encoding: .utf8).contains("A second"))
        #expect(try Data(contentsOf: firstB) == bContents)
    }

    @Test("a moved export is left alone and the next export writes a new file")
    func movedFileFallsBackToNewFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        let movedFolder = makeTemporaryDirectory()
        let moved = movedFolder.appendingPathComponent(first.lastPathComponent)
        try FileManager.default.moveItem(at: first, to: moved)
        let edited = try String(contentsOf: moved, encoding: .utf8) + "\noperator edit"
        try edited.write(to: moved, atomically: true, encoding: .utf8)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(FileManager.default.fileExists(atPath: second.path))
        #expect(try entryNames(in: destination).count == 1)
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))
        let movedContents = try String(contentsOf: moved, encoding: .utf8)
        #expect(movedContents.contains("First notes"))
        #expect(movedContents.contains("operator edit"))
        #expect(movedContents.contains("Second notes") == false)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == second.path)
    }

    @Test("an unreadable index is treated as empty")
    func unreadableIndexIsTreatedAsEmpty() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        try "not json".write(to: exporter.indexURL, atomically: true, encoding: .utf8)

        let urls = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config))
        let url = try #require(urls.first)

        #expect(FileManager.default.fileExists(atPath: url.path))
        exporter.waitForPendingLogWrites()
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        let unreadable = log.split(separator: "\n").filter { $0.contains("export index unreadable") }
        #expect(unreadable.count == 1)
        let index = try readIndex(exporter)
        #expect(index.count == 1)
        #expect(index["1.md"] != nil)
    }

    @Test("the index holds the meeting id and the path only")
    func indexRecordsIDAndPathOnly() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let url = try #require(await exporter.performExport(meeting: makeMeeting(id: 7), config: config)?.first)

        let data = try Data(contentsOf: exporter.indexURL)
        let raw = try #require(String(data: data, encoding: .utf8))
        let json = try JSONSerialization.jsonObject(with: data)
        let object = try #require(json as? [String: Any])

        #expect(object.count == 1)
        let value = try #require(object["7.md"] as? [String: Any])
        #expect(Set(value.keys) == ["path", "kind", "size", "modified"])
        #expect(value["path"] as? String == url.path)
        #expect(raw.contains("Ship export feature") == false)
        #expect(raw.contains("Hello everyone") == false)
        #expect(raw.contains("Weekly Standup") == false)
    }

    @Test("the index file is swapped in whole, never rewritten in place")
    func exportIndexIsReplacedNotRewritten() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        _ = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)
        let firstIndex = try Data(contentsOf: exporter.indexURL)

        // The link names the same file only while the index is written in place, so it
        // keeps the earlier bytes once a save swaps in a fresh file.
        let linkedIndex = support.appendingPathComponent("linked-index.json")
        try FileManager.default.linkItem(at: exporter.indexURL, to: linkedIndex)

        _ = try #require(await exporter.performExport(meeting: makeMeeting(id: 2), config: config)?.first)

        #expect(try Data(contentsOf: exporter.indexURL) != firstIndex)
        #expect(try Data(contentsOf: linkedIndex) == firstIndex)
    }

    @Test("export log rotates past one megabyte")
    func exportLogRotatesPastOneMegabyte() throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)

        _ = FileManager.default.createFile(
            atPath: exporter.logURL.path,
            contents: Data(repeating: 0x61, count: 1_048_577)
        )

        exporter.recordMeetingLookupFailure(meetingID: 1, error: nil)
        exporter.waitForPendingLogWrites()

        let rotated = support.appendingPathComponent("meeting-markdown-export.log.1")
        let attributes = try FileManager.default.attributesOfItem(atPath: rotated.path)
        let rotatedSize = (attributes[.size] as? NSNumber)?.uint64Value
        #expect(rotatedSize == 1_048_577)

        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        let lines = log.split(separator: "\n")
        #expect(lines.count == 1)
        let matching = lines.filter { $0.contains("persisted meeting not found id=1") }
        #expect(matching.count == 1)
    }

    @Test("export log of exactly one megabyte is not rotated")
    func exportLogAtOneMegabyteIsNotRotated() throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)

        _ = FileManager.default.createFile(
            atPath: exporter.logURL.path,
            contents: Data(repeating: 0x61, count: 1_048_576)
        )

        exporter.recordMeetingLookupFailure(meetingID: 1, error: nil)
        exporter.waitForPendingLogWrites()

        let rotated = support.appendingPathComponent("meeting-markdown-export.log.1")
        #expect(FileManager.default.fileExists(atPath: rotated.path) == false)
        let attributes = try FileManager.default.attributesOfItem(atPath: exporter.logURL.path)
        let logSize = (attributes[.size] as? NSNumber)?.uint64Value
        #expect((logSize ?? 0) > 1_048_576)
    }

    @Test("rotating the export log replaces the previous rotated generation")
    func exportLogRotationReplacesPreviousGeneration() throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)

        // A rotated copy left by an earlier rotation must not survive as a second
        // generation, because only the newest older log is kept.
        let rotated = support.appendingPathComponent("meeting-markdown-export.log.1")
        _ = FileManager.default.createFile(atPath: rotated.path, contents: Data("old".utf8))

        _ = FileManager.default.createFile(
            atPath: exporter.logURL.path,
            contents: Data(repeating: 0x61, count: 1_048_577)
        )

        exporter.recordMeetingLookupFailure(meetingID: 1, error: nil)
        exporter.waitForPendingLogWrites()

        let attributes = try FileManager.default.attributesOfItem(atPath: rotated.path)
        let rotatedSize = (attributes[.size] as? NSNumber)?.uint64Value
        #expect(rotatedSize == 1_048_577)

        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        let lines = log.split(separator: "\n").filter { !$0.isEmpty }
        #expect(lines.count == 1)
        #expect(try entryNames(in: support) == ["meeting-markdown-export.log", "meeting-markdown-export.log.1"])
    }

    @Test("a blocked export log rotation keeps the previous generation and the log")
    func exportLogRotationBlockedByDirectoryKeepsPreviousGeneration() throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)

        // A directory at the rotated name cannot be replaced, so the rotation must fail
        // without touching it, and the log it could not move must stay readable.
        let rotated = support.appendingPathComponent("meeting-markdown-export.log.1")
        try FileManager.default.createDirectory(at: rotated, withIntermediateDirectories: true)
        let child = rotated.appendingPathComponent("kept.txt")
        try "operator file".write(to: child, atomically: true, encoding: .utf8)

        let logText = String(repeating: "a", count: 1_048_577)
        _ = FileManager.default.createFile(atPath: exporter.logURL.path, contents: Data(logText.utf8))

        exporter.recordMeetingLookupFailure(meetingID: 1, error: nil)
        exporter.waitForPendingLogWrites()

        #expect(FileManager.default.fileExists(atPath: rotated.path))
        #expect(FileManager.default.fileExists(atPath: child.path))
        #expect(try String(contentsOf: child, encoding: .utf8) == "operator file")

        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.hasPrefix(logText))
        let failureRange = try #require(log.firstRange(of: "log rotation failed"))
        let triggerRange = try #require(log.firstRange(of: "persisted meeting not found id=1"))
        #expect(failureRange.lowerBound < triggerRange.lowerBound)
        // The earlier log text has no trailing newline, so the rotation report continues
        // its last line and must still open with the timestamp of this write.
        #expect(log.dropFirst(logText.count).hasPrefix("[2"))
        #expect(try entryNames(in: support) == ["meeting-markdown-export.log", "meeting-markdown-export.log.1"])
    }

    @Test("a leftover rotation file does not block the next rotation")
    func exportLogRotationClearsLeftoverTemporaryFile() throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)

        // An interrupted earlier rotation can leave the staging name behind.
        let staged = support.appendingPathComponent("meeting-markdown-export.log.1.new")
        _ = FileManager.default.createFile(atPath: staged.path, contents: Data("interrupted".utf8))

        let logText = String(repeating: "a", count: 1_048_577)
        _ = FileManager.default.createFile(atPath: exporter.logURL.path, contents: Data(logText.utf8))

        exporter.recordMeetingLookupFailure(meetingID: 1, error: nil)
        exporter.waitForPendingLogWrites()

        let rotated = support.appendingPathComponent("meeting-markdown-export.log.1")
        #expect(try String(contentsOf: rotated, encoding: .utf8) == logText)

        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        let lines = log.split(separator: "\n").filter { !$0.isEmpty }
        #expect(lines.count == 1)
        #expect(lines.filter { $0.contains("persisted meeting not found id=1") }.count == 1)
        #expect(try entryNames(in: support) == ["meeting-markdown-export.log", "meeting-markdown-export.log.1"])
    }

    @Test("a log line starts with the ISO timestamp of its own write")
    func logLineStartsWithISOTimestamp() throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(
            supportDirectory: support,
            dateProvider: { Date(timeIntervalSince1970: 1_700_000_000) }
        )

        // The log must already exist so this write does not also report the rotation
        // failure that a missing log produces.
        _ = FileManager.default.createFile(atPath: exporter.logURL.path, contents: Data())

        exporter.recordMeetingLookupFailure(meetingID: 1, error: nil)
        exporter.waitForPendingLogWrites()

        // The formatter prints GMT regardless of the machine time zone, so the
        // expected line does not depend on where the tests run.
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log == "[2023-11-14T22:13:20Z] export failed: persisted meeting not found id=1\n")
    }

    @Test("the index drops entries whose file is gone and never touches files")
    func indexDropsEntriesWhoseFilesAreGone() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        let movedFolder = makeTemporaryDirectory()
        let moved = movedFolder.appendingPathComponent(first.lastPathComponent)
        try FileManager.default.moveItem(at: first, to: moved)

        let movedBytes = try Data(contentsOf: moved)

        let second = try #require(
            await exporter.performExport(meeting: makeMeeting(id: 2, title: "Other Meeting"), config: config)?.first
        )

        let index = try readIndex(exporter)
        #expect(index.count == 1)
        #expect(index["2.md"]?.path == second.path)

        #expect(FileManager.default.fileExists(atPath: moved.path))
        #expect(try Data(contentsOf: moved) == movedBytes)
        #expect(try entryNames(in: destination).count == 1)
    }

    @Test("second PDF export of the same meeting replaces its file")
    func secondPDFExportReplacesFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportFileFormat = MeetingAutoExportFileFormat.pdf.rawValue

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )
        let firstData = try Data(contentsOf: first)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path == first.path)
        #expect(try entryNames(in: destination).count == 1)
        let secondData = try Data(contentsOf: second)
        #expect(secondData != firstData)
        #expect(secondData.starts(with: Data("%PDF".utf8)))
        let document = try #require(PDFDocument(url: second))
        #expect(document.string?.contains("Second notes") == true)
    }

    @Test("a PDF export leaves no temporary file behind")
    func pdfExportLeavesNoTemporaryFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportFileFormat = MeetingAutoExportFileFormat.pdf.rawValue

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        let afterNewExport = try entryNames(in: destination)
        #expect(afterNewExport.count == 1)
        #expect(afterNewExport.contains { $0.hasPrefix(".muesli-export-") } == false)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path == first.path)
        let afterReplace = try entryNames(in: destination)
        #expect(afterReplace.count == 1)
        #expect(afterReplace.contains { $0.hasPrefix(".muesli-export-") } == false)
        #expect(try Data(contentsOf: second).starts(with: Data("%PDF".utf8)))
    }

    @Test("an operator edit of an exported PDF keeps it and the next export is numbered")
    func editedPDFExportIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportFileFormat = MeetingAutoExportFileFormat.pdf.rawValue

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        var edited = try Data(contentsOf: first)
        edited.append(contentsOf: Data("\noperator edit".utf8))
        try edited.write(to: first)
        let editedBytes = try Data(contentsOf: first)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.pdf"))
        #expect(try Data(contentsOf: first) == editedBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.pdf"]?.path == second.path)
    }

    @Test("a foreign file at the PDF export name is left alone")
    func foreignFileAtPDFExportNameIsLeftAlone() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportFileFormat = MeetingAutoExportFileFormat.pdf.rawValue

        let existing = destination.appendingPathComponent("2026-04-14-weekly-standup-notes.pdf")
        let foreignBytes = Data("operator file at the export name".utf8)
        try foreignBytes.write(to: existing)

        let url = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        #expect(url.path != existing.path)
        #expect(url.lastPathComponent == "2026-04-14-weekly-standup-notes-2.pdf")
        #expect(try Data(contentsOf: existing) == foreignBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.pdf"]?.path == url.path)
    }

    @Test("a PDF replace whose second file check fails keeps the unrelated file")
    func pdfReplaceAfterFileSwapFallsBackToNumberedFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportFileFormat = MeetingAutoExportFileFormat.pdf.rawValue

        let seeded = MeetingMarkdownAutoExporter(supportDirectory: support)
        let first = try #require(
            await seeded.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        let foreignBytes = Data("a different file".utf8)
        let swapping = SecondLookupFileManager(indexedPath: first.path, foreignContents: foreignBytes)
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support, fileManager: swapping)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(swapping.didSwap)
        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.pdf"))
        #expect(try Data(contentsOf: first) == foreignBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.pdf"]?.path == second.path)
    }

    @Test("a name freed by a moved export is not overwritten for the earlier meeting")
    func pathReusedByAnotherMeetingIsNotOverwritten() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let firstA = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- A first"),
                config: config
            )?.first
        )

        let movedFolder = makeTemporaryDirectory()
        let moved = movedFolder.appendingPathComponent(firstA.lastPathComponent)
        try FileManager.default.moveItem(at: firstA, to: moved)

        let firstB = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 2, formattedNotes: "## Key Points\n\n- B notes"),
                config: config
            )?.first
        )
        #expect(firstB.path == firstA.path)
        let bContents = try Data(contentsOf: firstB)

        let secondA = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- A second"),
                config: config
            )?.first
        )

        #expect(secondA.path != firstA.path)
        #expect(secondA.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: firstB) == bContents)
        #expect(try entryNames(in: destination).count == 2)
        #expect(try String(contentsOf: moved, encoding: .utf8).contains("A first"))
    }

    @Test("a changed export folder gets a new file and the old folder is left alone")
    func changedFolderWritesNewFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        let secondDestination = makeTemporaryDirectory()
        config.autoExportMarkdownFolderPath = secondDestination.path

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.deletingLastPathComponent().path == secondDestination.standardizedFileURL.path)
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))
        let firstContents = try String(contentsOf: first, encoding: .utf8)
        #expect(firstContents.contains("First notes"))
        #expect(firstContents.contains("Second notes") == false)
    }

    @Test("a different content kind writes a new file and keeps the notes file")
    func changedContentKindWritesNewFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let notes = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        config.autoExportMarkdownContent = MeetingExportContent.transcript.rawValue
        let transcript = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        #expect(transcript.lastPathComponent.hasSuffix("-transcript.md"))
        #expect(try entryNames(in: destination).count == 2)
        let notesContents = try String(contentsOf: notes, encoding: .utf8)
        #expect(notesContents.contains("## Key Points"))
        #expect(notesContents.contains("## Raw Transcript") == false)
    }

    @Test("a full meeting file with a notes-like title is not overwritten by a notes export")
    func fullMeetingFileWithNotesLikeTitleIsNotOverwritten() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportMarkdownContent = MeetingExportContent.fullMeeting.rawValue

        let full = try #require(
            await exporter.performExport(meeting: makeMeeting(id: 1, title: "Team Notes"), config: config)?.first
        )
        let fullData = try Data(contentsOf: full)

        config.autoExportMarkdownContent = MeetingExportContent.notes.rawValue
        let notes = try #require(
            await exporter.performExport(meeting: makeMeeting(id: 1, title: "Team Notes"), config: config)?.first
        )

        #expect(notes.path != full.path)
        #expect(notes.lastPathComponent.hasSuffix("-notes-notes.md"))
        #expect(try entryNames(in: destination).count == 2)
        #expect(try Data(contentsOf: full) == fullData)
    }

    @Test("a symbolic link at the indexed path is never written through")
    func symlinkAtIndexedPathIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        let targetFolder = makeTemporaryDirectory()
        let target = targetFolder.appendingPathComponent("target.txt")
        try "operator file".write(to: target, atomically: true, encoding: .utf8)

        try FileManager.default.removeItem(at: first)
        try FileManager.default.createSymbolicLink(at: first, withDestinationURL: target)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(try String(contentsOf: target, encoding: .utf8) == "operator file")
        #expect(FileManager.default.fileExists(atPath: second.path))
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))
        let linkDestination = try FileManager.default.destinationOfSymbolicLink(atPath: first.path)
        #expect(linkDestination.hasSuffix("target.txt"))
        #expect(second.path != first.path)
    }

    @Test("an unwritable index never blocks an export")
    func unwritableIndexNeverBlocksExport() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        try FileManager.default.createDirectory(at: exporter.indexURL, withIntermediateDirectories: true)

        let url = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        #expect(FileManager.default.fileExists(atPath: url.path))
        #expect(try String(contentsOf: url, encoding: .utf8).contains("# Weekly Standup"))

        exporter.waitForPendingLogWrites()
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.contains("export index unreadable"))
        #expect(log.contains("export index not saved"))
    }

    @Test("a failed replacement is logged and the export is written to a new file")
    func replaceFailureFallsBackToNewFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        try FileManager.default.setAttributes([.immutable: true], ofItemAtPath: first.path)
        defer { try? FileManager.default.setAttributes([.immutable: false], ofItemAtPath: first.path) }

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))
        let firstContents = try String(contentsOf: first, encoding: .utf8)
        #expect(firstContents.contains("First notes"))
        #expect(firstContents.contains("Second notes") == false)

        let failedIndex = try readIndex(exporter)
        #expect(failedIndex["1.md"]?.path == first.path)

        exporter.waitForPendingLogWrites()
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        let failureLine = try #require(log.split(separator: "\n").first { $0.contains("replace failed") })
        #expect(failureLine.contains(first.path))
        #expect(failureLine.contains(second.path))

        try FileManager.default.setAttributes([.immutable: false], ofItemAtPath: first.path)
        let third = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Third notes"),
                config: config
            )?.first
        )

        #expect(third.path == first.path)
        #expect(try String(contentsOf: first, encoding: .utf8).contains("Third notes"))
        #expect(try entryNames(in: destination).count == 2)
    }

    @Test("a renamed meeting replaces its file for the same kind only")
    func renamedMeetingReplacesSameKindOnly() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(
                    id: 1,
                    title: "Weekly Standup",
                    formattedNotes: "## Key Points\n\n- First notes"
                ),
                config: config
            )?.first
        )
        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(
                    id: 1,
                    title: "Renamed Meeting",
                    formattedNotes: "## Key Points\n\n- Second notes"
                ),
                config: config
            )?.first
        )

        #expect(second.path == first.path)
        #expect(try entryNames(in: destination).count == 1)
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))

        config.autoExportMarkdownContent = MeetingExportContent.transcript.rawValue
        let third = try #require(
            await exporter.performExport(meeting: makeMeeting(id: 1, title: "Renamed Meeting"), config: config)?.first
        )

        #expect(third.path != first.path)
        #expect(third.lastPathComponent.hasSuffix("-transcript.md"))
        #expect(try entryNames(in: destination).count == 2)
        let notesContents = try String(contentsOf: first, encoding: .utf8)
        #expect(notesContents.contains("Second notes"))
        #expect(notesContents.contains("## Raw Transcript") == false)
    }

    @Test("a deleted destination folder is created again for the next export")
    func deletedFolderGetsNewFileOnNextExport() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        _ = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )
        try FileManager.default.removeItem(at: destination)

        let urls = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )
        )
        let second = try #require(urls.first)

        #expect(FileManager.default.fileExists(atPath: second.path))
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))
        #expect(try entryNames(in: destination).count == 1)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == second.path)
    }

    @Test("meeting lookup failures are written to export log")
    func lookupFailureWritesLog() throws {
        let support = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)

        exporter.recordMeetingLookupFailure(meetingID: 42, error: nil)
        exporter.waitForPendingLogWrites()

        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.contains("persisted meeting not found id=42"))
    }

    @Test("creates destination folder when missing")
    func createsMissingFolder() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory().appendingPathComponent("nested/notes", isDirectory: true)
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let url = try #require(await exporter.performExport(meeting: makeMeeting(), config: config)?.first)

        #expect(FileManager.default.fileExists(atPath: url.path))
        #expect(url.deletingLastPathComponent().path == destination.standardizedFileURL.path)
    }

    @Test("PDF format writes a PDF file")
    func pdfFormatWritesPDF() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportFileFormat = MeetingAutoExportFileFormat.pdf.rawValue

        let urls = try #require(await exporter.performExport(meeting: makeMeeting(), config: config))

        #expect(urls.count == 1)
        let url = try #require(urls.first)
        #expect(url.lastPathComponent == "2026-04-14-weekly-standup-notes.pdf")
        #expect(try Data(contentsOf: url).starts(with: Data("%PDF".utf8)))
        let document = try #require(PDFDocument(url: url))
        #expect(document.string?.contains("Exported with muesli") == true)
        #expect(document.string?.contains("base64") == false)
    }

    @Test("Markdown and PDF format writes both files")
    func markdownAndPDFFormatWritesBothFiles() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportFileFormat = MeetingAutoExportFileFormat.markdownAndPDF.rawValue

        let urls = try #require(await exporter.performExport(meeting: makeMeeting(), config: config))
        let extensions = Set(urls.map(\.pathExtension))

        #expect(urls.count == 2)
        #expect(extensions == ["md", "pdf"])
        for url in urls {
            #expect(FileManager.default.fileExists(atPath: url.path))
            if url.pathExtension == "md" {
                #expect(try String(contentsOf: url, encoding: .utf8).hasSuffix(MeetingExportBranding.markdownFooter))
            } else {
                #expect(PDFDocument(url: url)?.string?.contains("Exported with muesli") == true)
            }
        }
    }

    @Test("a renamed full meeting file is not replaced by a notes export")
    func renamedFullMeetingIsNotReplacedByNotesExport() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportMarkdownContent = MeetingExportContent.fullMeeting.rawValue

        let full = try #require(
            await exporter.performExport(meeting: makeMeeting(id: 1, title: "Team Notes"), config: config)?.first
        )
        let fullBytes = try Data(contentsOf: full)

        config.autoExportMarkdownContent = MeetingExportContent.notes.rawValue
        let notes = try #require(
            await exporter.performExport(meeting: makeMeeting(id: 1, title: "Team Standup"), config: config)?.first
        )

        #expect(notes.path != full.path)
        #expect(try Data(contentsOf: full) == fullBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == notes.path)
        #expect(index["1.md"]?.kind == .notes)
    }

    @Test("an index in the old string format never replaces the file it points at")
    func legacyStringIndexIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let existing = destination.appendingPathComponent("2026-04-14-weekly-standup-notes.md")
        try "# Kept by the operator\n".write(to: existing, atomically: true, encoding: .utf8)
        let existingBytes = try Data(contentsOf: existing)
        try JSONEncoder().encode(["1.md": existing.path]).write(to: exporter.indexURL, options: .atomic)

        let url = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        #expect(url.path != existing.path)
        #expect(url.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: existing) == existingBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == url.path)
        #expect(index["1.md"]?.kind == .notes)

        exporter.waitForPendingLogWrites()
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.contains("export index unreadable") == false)
    }

    @Test("an index entry without a kind never replaces its file")
    func entryWithoutKindIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let existing = destination.appendingPathComponent("2026-04-14-weekly-standup-notes.md")
        try "# Kept by the operator\n".write(to: existing, atomically: true, encoding: .utf8)
        let existingBytes = try Data(contentsOf: existing)
        let kindless: [String: ExportIndexEntry] = ["1.md": ExportIndexEntry(path: existing.path)]
        try JSONEncoder().encode(kindless).write(to: exporter.indexURL, options: .atomic)

        let url = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        #expect(url.path != existing.path)
        #expect(url.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: existing) == existingBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == url.path)
    }

    @Test("an operator edit stops the next export from replacing the file")
    func editedExportIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        let edited = try String(contentsOf: first, encoding: .utf8) + "\n- operator addition"
        try edited.write(to: first, atomically: true, encoding: .utf8)
        let editedBytes = try Data(contentsOf: first)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: first) == editedBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == second.path)
    }

    @Test("a foreign file that took over the export name is left alone")
    func foreignFileAtExportNameIsLeftAlone() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        let movedFolder = makeTemporaryDirectory()
        let moved = movedFolder.appendingPathComponent(first.lastPathComponent)
        try FileManager.default.moveItem(at: first, to: moved)
        let foreignBytes = Data("# Someone else's file\n".utf8)
        try foreignBytes.write(to: first)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: first) == foreignBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == second.path)
    }

    @Test("a file that vanishes during the replace is left alone")
    func vanishedFileDuringReplaceIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let firstExport = MeetingMarkdownAutoExporter(supportDirectory: support)
        let first = try #require(await firstExport.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        let foreignContents = Data("# Unrelated file\n".utf8)
        let swapping = ReplacingFileManager(indexedPath: first.path, foreignContents: foreignContents)
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support, fileManager: swapping)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(swapping.didSwap)
        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: first) == foreignContents)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == second.path)
    }

    @Test("the index sweep touches a bounded number of entries per export")
    func indexSweepTouchesABoundedNumberOfEntries() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let seedFolder = makeTemporaryDirectory()
        let seeded = MeetingMarkdownAutoExporter(supportDirectory: support)

        var index: [String: ExportIndexEntry] = [:]
        var watchedPaths: Set<String> = []
        for number in 1...100 {
            let file = seedFolder.appendingPathComponent("seed-\(number).md")
            try "seed".write(to: file, atomically: true, encoding: .utf8)
            watchedPaths.insert(file.path)
            index["\(number).md"] = ExportIndexEntry(path: file.path, kind: .notes, size: 4, modified: 0)
        }
        try JSONEncoder().encode(index).write(to: seeded.indexURL, options: .atomic)

        let counting = CountingFileManager(watchedPaths: watchedPaths)
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support, fileManager: counting)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        _ = try #require(await exporter.performExport(meeting: makeMeeting(id: 999), config: config)?.first)

        // One sweep of at most 16 entries, plus the lookups this export makes for its
        // own key, which sorts after every seeded one.
        let sweepAllowance = 16
        let ownKeyAllowance = 4
        #expect(counting.watchedLookups <= sweepAllowance + ownKeyAllowance)

        for number in 1...100 {
            try FileManager.default.removeItem(at: seedFolder.appendingPathComponent("seed-\(number).md"))
        }
        for _ in 0..<10 {
            _ = try #require(await exporter.performExport(meeting: makeMeeting(id: 999), config: config)?.first)
        }

        let remaining = try readIndex(exporter)
        #expect(remaining.count == 1)
        #expect(remaining["999.md"]?.path != nil)
    }
    @Test("an entry without a kind but a valid fingerprint never replaces its file")
    func entryWithoutKindButValidFingerprintIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )
        let firstBytes = try Data(contentsOf: first)
        try pinFingerprint(exporter, key: "1.md", file: first)
        try editIndexEntry(exporter, key: "1.md", removing: ["kind"])

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: first) == firstBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == second.path)
    }

    @Test("an entry whose size does not match the file never replaces it")
    func entryWithWrongSizeIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )
        let firstBytes = try Data(contentsOf: first)
        let fingerprint = try pinFingerprint(exporter, key: "1.md", file: first)
        try editIndexEntry(exporter, key: "1.md", setting: ["size": NSNumber(value: fingerprint.size + 1)])

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: first) == firstBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == second.path)
    }

    @Test("an entry whose modification time does not match the file never replaces it")
    func entryWithWrongModifiedIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )
        let firstBytes = try Data(contentsOf: first)
        let fingerprint = try pinFingerprint(exporter, key: "1.md", file: first)
        try editIndexEntry(exporter, key: "1.md", setting: ["modified": NSNumber(value: fingerprint.modified + 100)])

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: first) == firstBytes)
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == second.path)
    }

    @Test("an entry missing its size or modification time never replaces its file")
    func entryMissingSizeOrModifiedIsNotReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )
        let firstBytes = try Data(contentsOf: first)
        try pinFingerprint(exporter, key: "1.md", file: first)
        try editIndexEntry(exporter, key: "1.md", removing: ["size"])

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try Data(contentsOf: first) == firstBytes)
        #expect(try entryNames(in: destination).count == 2)
        let secondBytes = try Data(contentsOf: second)

        try editIndexEntry(exporter, key: "1.md", removing: ["modified"])

        let third = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Third notes"),
                config: config
            )?.first
        )

        #expect(third.path != second.path)
        #expect(third.lastPathComponent.hasSuffix("-3.md"))
        #expect(try Data(contentsOf: second) == secondBytes)
        #expect(try entryNames(in: destination).count == 3)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == third.path)
    }

    @Test("an indexed directory is never replaced by an export")
    func indexedDirectoryIsNeverReplaced() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let folderAtExportName = destination.appendingPathComponent(
            "2026-04-14-weekly-standup-notes.md",
            isDirectory: true
        )
        try FileManager.default.createDirectory(at: folderAtExportName, withIntermediateDirectories: true)
        let attributes = try FileManager.default.attributesOfItem(atPath: folderAtExportName.path)
        let size = try #require((attributes[.size] as? NSNumber)?.uint64Value)
        let modified = try #require((attributes[.modificationDate] as? Date)?.timeIntervalSince1970)
        let seeded: [String: ExportIndexEntry] = [
            "1.md": ExportIndexEntry(
                path: folderAtExportName.path,
                kind: .notes,
                size: size,
                modified: modified
            )
        ]
        try JSONEncoder().encode(seeded).write(to: exporter.indexURL, options: .atomic)

        let written = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        #expect(FileManager.default.fileExists(atPath: folderAtExportName.path))
        let keptAttributes = try FileManager.default.attributesOfItem(atPath: folderAtExportName.path)
        #expect((keptAttributes[.type] as? FileAttributeType) == .typeDirectory)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folderAtExportName.path).isEmpty)
        #expect(written.path != folderAtExportName.path)
        #expect(written.lastPathComponent.hasSuffix("-2.md"))
        #expect(try entryNames(in: destination).count == 2)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == written.path)

        exporter.waitForPendingLogWrites()
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.contains("replaced:") == false)
        #expect(log.contains("replace failed") == false)
    }

    @Test("a legacy string index value decodes with nothing recorded about the file")
    func legacyIndexValueDecodesWithNothingRecorded() throws {
        let json = Data("{\"1.md\":\"/some/old/path.md\"}".utf8)
        let index = try JSONDecoder().decode([String: ExportIndexEntry].self, from: json)
        let entry = try #require(index["1.md"])

        #expect(entry.path == "/some/old/path.md")
        #expect(entry.kind == nil)
        #expect(entry.size == nil)
        #expect(entry.modified == nil)
    }

    @Test("a moved file is followed by a clean replace in place")
    func movedFileIsFollowedByCleanInPlaceReplace() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        let movedFolder = makeTemporaryDirectory()
        let moved = movedFolder.appendingPathComponent(first.lastPathComponent)
        try FileManager.default.moveItem(at: first, to: moved)
        let movedBytes = try Data(contentsOf: moved)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path == first.path)
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))

        let third = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Third notes"),
                config: config
            )?.first
        )

        #expect(third.path == second.path)
        let replaced = try String(contentsOf: third, encoding: .utf8)
        #expect(replaced.contains("Third notes"))
        #expect(replaced.contains("Second notes") == false)
        #expect(try entryNames(in: destination).count == 1)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == third.path)
        #expect(try Data(contentsOf: moved) == movedBytes)

        exporter.waitForPendingLogWrites()
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.contains("replace failed") == false)
    }

    @Test("an indexed path that no longer exists is never recreated")
    func indexedPathThatNoLongerExistsIsNeverRecreated() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let stale = destination.appendingPathComponent("custom-old-name.md")
        let seeded: [String: ExportIndexEntry] = [
            "1.md": ExportIndexEntry(path: stale.path, kind: .notes, size: 10, modified: 1_700_000_000)
        ]
        try JSONEncoder().encode(seeded).write(to: exporter.indexURL, options: .atomic)

        let url = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        #expect(url.lastPathComponent != "custom-old-name.md")
        #expect(FileManager.default.fileExists(atPath: stale.path) == false)
        #expect(try entryNames(in: destination).count == 1)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == url.path)

        exporter.waitForPendingLogWrites()
        let log = try String(contentsOf: exporter.logURL, encoding: .utf8)
        #expect(log.contains("replaced:") == false)
    }

    @Test("one exported file holds a single index key")
    func samePathIsOwnedByOneIndexKey() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let first = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )

        // Both keys name the same replaceable file, which only one meeting may own once
        // either of them is written again.
        let attributes = try FileManager.default.attributesOfItem(atPath: first.path)
        let size = try #require((attributes[.size] as? NSNumber)?.uint64Value)
        let modified = try #require((attributes[.modificationDate] as? Date)?.timeIntervalSince1970)
        let shared = ExportIndexEntry(path: first.path, kind: .notes, size: size, modified: modified)
        try JSONEncoder().encode(["1.md": shared, "2.md": shared]).write(to: exporter.indexURL, options: .atomic)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 2, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(second.path == first.path)
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))
        let index = try readIndex(exporter)
        #expect(Set(index.keys) == ["2.md"])
        #expect(index["2.md"]?.path == first.path)
    }

    @Test("a failed replacement never deletes the earlier export")
    func failedReplaceNeverDeletesTheOldFile() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path

        let seeded = MeetingMarkdownAutoExporter(supportDirectory: support)
        let first = try #require(
            await seeded.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- First notes"),
                config: config
            )?.first
        )
        let firstBytes = try Data(contentsOf: first)

        let refusing = RefusingReplaceFileManager()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support, fileManager: refusing)

        let second = try #require(
            await exporter.performExport(
                meeting: makeMeeting(id: 1, formattedNotes: "## Key Points\n\n- Second notes"),
                config: config
            )?.first
        )

        #expect(refusing.didRefuseReplace)
        #expect(second.path != first.path)
        #expect(second.lastPathComponent.hasSuffix("-2.md"))
        #expect(try String(contentsOf: second, encoding: .utf8).contains("Second notes"))
        #expect(FileManager.default.fileExists(atPath: first.path))
        #expect(try Data(contentsOf: first) == firstBytes)
        #expect(refusing.removedPaths.contains(first.path) == false)
        let index = try readIndex(exporter)
        #expect(index["1.md"]?.path == first.path)
    }

    @Test("a PDF export always removes its temporary file")
    func pdfTemporaryFileIsAlwaysCleanedUp() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportFileFormat = MeetingAutoExportFileFormat.pdf.rawValue

        // A successful export hides the cleanup because the rendered file is moved to
        // its destination, so the removal it still asks for is what has to be observed.
        let recording = RecordingRemovalFileManager()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support, fileManager: recording)

        let url = try #require(await exporter.performExport(meeting: makeMeeting(id: 1), config: config)?.first)

        #expect(url.pathExtension == "pdf")
        let cleanedPartials = recording.removedPaths.filter { removedPath in
            let name = (removedPath as NSString).lastPathComponent
            return name.hasPrefix(".muesli-export-") && name.hasSuffix(".pdf.partial")
        }
        #expect(cleanedPartials.isEmpty == false)
        let entries = try entryNames(in: destination)
        #expect(entries.contains { $0.hasPrefix(".muesli-export-") } == false)
    }

    // MARK: - Helpers

    private func makeMeeting(
        id: Int64 = 1,
        title: String = "Weekly Standup",
        startTime: String = "2026-04-14T10:00:00",
        rawTranscript: String = "[00:00:05] You: Hello everyone\n[00:00:10] Speaker 1: Hi there",
        formattedNotes: String = "## Key Points\n\n- Discussed roadmap\n- **Action item:** Ship export feature"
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
            .appendingPathComponent("markdown-auto-export-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func readIndex(_ exporter: MeetingMarkdownAutoExporter) throws -> [String: ExportIndexEntry] {
        let data = try Data(contentsOf: exporter.indexURL)
        return try JSONDecoder().decode([String: ExportIndexEntry].self, from: data)
    }

    private func entryNames(in folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    }
    /// Rewrites a single index entry on disk so a test can put one recorded field out
    /// of line while the exported file itself stays untouched.
    private func editIndexEntry(
        _ exporter: MeetingMarkdownAutoExporter,
        key: String,
        removing removedFields: [String] = [],
        setting fields: [String: Any] = [:]
    ) throws {
        let data = try Data(contentsOf: exporter.indexURL)
        let json = try JSONSerialization.jsonObject(with: data)
        var object = try #require(json as? [String: Any])
        var entry = try #require(object[key] as? [String: Any])
        for field in removedFields {
            entry.removeValue(forKey: field)
        }
        for (field, value) in fields {
            entry[field] = value
        }
        object[key] = entry
        try JSONSerialization.data(withJSONObject: object).write(to: exporter.indexURL, options: .atomic)
    }

    /// Records the fingerprint a file carries right now, resting the modification time
    /// on a whole second so the recorded value survives a JSON round trip exactly.
    @discardableResult
    private func pinFingerprint(
        _ exporter: MeetingMarkdownAutoExporter,
        key: String,
        file: URL
    ) throws -> (size: UInt64, modified: Double) {
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)],
            ofItemAtPath: file.path
        )
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        let size = try #require((attributes[.size] as? NSNumber)?.uint64Value)
        let modified = try #require((attributes[.modificationDate] as? Date)?.timeIntervalSince1970)
        try editIndexEntry(
            exporter,
            key: key,
            setting: [
                "size": NSNumber(value: size),
                "modified": NSNumber(value: modified)
            ]
        )
        return (size, modified)
    }


    /// Deletes the indexed file and puts an unrelated file in its place while the
    /// exporter is preparing the replacement, which is the window the second file
    /// check has to survive.
    private final class ReplacingFileManager: FileManager {
        private let indexedPath: String
        private let foreignContents: Data
        private(set) var didSwap = false

        init(indexedPath: String, foreignContents: Data) {
            self.indexedPath = indexedPath
            self.foreignContents = foreignContents
            super.init()
        }

        override func url(
            for directory: FileManager.SearchPathDirectory,
            in domain: FileManager.SearchPathDomainMask,
            appropriateFor url: URL?,
            create: Bool
        ) throws -> URL {
            if directory == .itemReplacementDirectory, !didSwap {
                didSwap = true
                try? removeItem(atPath: indexedPath)
                _ = createFile(atPath: indexedPath, contents: foreignContents)
            }
            return try super.url(for: directory, in: domain, appropriateFor: url, create: create)
        }
    }

    /// Puts an unrelated file of a different size in place of the indexed file on the
    /// second attribute lookup, which is the window the re-check before the replace has
    /// to survive. The first lookup is the one that decides whether the file is
    /// replaceable at all.
    private final class SecondLookupFileManager: FileManager {
        private let indexedPath: String
        private let foreignContents: Data
        private var lookups = 0
        private(set) var didSwap = false

        init(indexedPath: String, foreignContents: Data) {
            self.indexedPath = indexedPath
            self.foreignContents = foreignContents
            super.init()
        }

        override func attributesOfItem(atPath path: String) throws -> [FileAttributeKey: Any] {
            if path == indexedPath {
                lookups += 1
                if lookups == 2 {
                    try? removeItem(atPath: indexedPath)
                    didSwap = createFile(atPath: indexedPath, contents: foreignContents)
                }
            }
            return try super.attributesOfItem(atPath: path)
        }
    }

    /// Counts the lookups the exporter makes on index paths it does not own.
    private final class CountingFileManager: FileManager {
        private let watchedPaths: Set<String>
        private(set) var watchedLookups = 0

        init(watchedPaths: Set<String>) {
            self.watchedPaths = watchedPaths
            super.init()
        }

        override func fileExists(atPath path: String) -> Bool {
            if watchedPaths.contains(path) { watchedLookups += 1 }
            return super.fileExists(atPath: path)
        }

        override func attributesOfItem(atPath path: String) throws -> [FileAttributeKey: Any] {
            if watchedPaths.contains(path) { watchedLookups += 1 }
            return try super.attributesOfItem(atPath: path)
        }
    }

    /// Refuses the staging directory a replace needs and records every removal the
    /// exporter asks for, so a failed replacement can be shown to leave the earlier
    /// file where it was.
    private final class RefusingReplaceFileManager: FileManager {
        private(set) var removedPaths: [String] = []
        private(set) var didRefuseReplace = false

        override func removeItem(atPath path: String) throws {
            removedPaths.append(path)
            try super.removeItem(atPath: path)
        }

        override func removeItem(at url: URL) throws {
            removedPaths.append(url.path)
            try super.removeItem(at: url)
        }

        override func url(
            for directory: FileManager.SearchPathDirectory,
            in domain: FileManager.SearchPathDomainMask,
            appropriateFor url: URL?,
            create: Bool
        ) throws -> URL {
            guard directory != .itemReplacementDirectory else {
                didRefuseReplace = true
                throw CocoaError(.fileWriteUnknown)
            }
            return try super.url(for: directory, in: domain, appropriateFor: url, create: create)
        }
    }

    /// Records every removal the exporter asks for, so the cleanup of a rendered PDF's
    /// temporary file is visible even when the export itself succeeds.
    private final class RecordingRemovalFileManager: FileManager {
        private(set) var removedPaths: [String] = []

        override func removeItem(atPath path: String) throws {
            removedPaths.append(path)
            try super.removeItem(atPath: path)
        }

        override func removeItem(at url: URL) throws {
            removedPaths.append(url.path)
            try super.removeItem(at: url)
        }
    }
}
