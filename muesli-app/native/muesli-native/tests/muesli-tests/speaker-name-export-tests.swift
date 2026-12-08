// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Export Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Speaker name export")
struct SpeakerNameExportTests {

    private let syntheticTranscript = "[00:00:05] You: synthetic opening\n[00:00:10] Speaker 1: synthetic answer\n[00:00:15] Speaker 2: as Speaker 1 said"
    private let speakerNames = ["Speaker 1": "Person A"]

    @Test("Each content kind shows the applied name instead of the label")
    func contentKindsShowAppliedName() {
        let meeting = makeMeeting()

        for content in [MeetingExportContent.transcript, .fullMeeting, .notes] {
            let markdown = MeetingExporter.buildMarkdown(meeting: meeting, content: content, speakerNames: speakerNames)
            #expect(markdown.contains("[00:00:10] Person A: synthetic answer"))
            #expect(!markdown.contains("[00:00:10] Speaker 1:"))
        }
    }

    @Test("A label spoken inside a line keeps its wording")
    func labelInsideLineStays() {
        let meeting = makeMeeting()

        for content in MeetingExportContent.allCases {
            let markdown = MeetingExporter.buildMarkdown(meeting: meeting, content: content, speakerNames: speakerNames)
            #expect(markdown.contains("[00:00:15] Speaker 2: as Speaker 1 said"))
            #expect(markdown.contains("[00:00:05] You: synthetic opening"))
        }
    }

    @Test("An empty name map matches an export that receives no names")
    func emptyMapMatchesPlainExport() {
        let meeting = makeMeeting()

        for content in MeetingExportContent.allCases {
            let withEmptyMap = MeetingExporter.buildMarkdown(meeting: meeting, content: content, speakerNames: [:])
            let withoutNames = MeetingExporter.buildMarkdown(meeting: meeting, content: content)
            #expect(withEmptyMap == withoutNames)
        }
    }

    @Test("The automatic export writes the applied name into the file")
    func automaticExportWritesName() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportMarkdownContent = MeetingExportContent.transcript.rawValue
        config.autoExportFileFormat = MeetingAutoExportFileFormat.markdown.rawValue

        let url = try #require(
            await exporter.performExport(meeting: makeMeeting(), config: config, speakerNames: speakerNames)?.first
        )

        #expect(url.pathExtension == "md")
        let written = try String(contentsOf: url, encoding: .utf8)
        #expect(written.contains("Person A: synthetic answer"))
        #expect(!written.contains("[00:00:10] Speaker 1:"))
    }

    @Test("No voice vector or voice field text reaches an export")
    func noVoiceDataInExport() {
        let meeting = makeMeeting()

        for content in MeetingExportContent.allCases {
            let markdown = MeetingExporter.buildMarkdown(meeting: meeting, content: content, speakerNames: speakerNames)
            #expect(!markdown.contains("embedding"))
            #expect(!markdown.contains("voiceprint"))
            #expect(!markdown.contains("Voiceprint"))
            // The branding footer carries the logo image, so the vector run is checked on the body alone.
            #expect(!MeetingExportBranding.removingFooter(from: markdown).contains("AAAA"))
        }
    }

    private func makeMeeting(
        id: Int64 = 1,
        title: String = "Weekly Standup",
        startTime: String = "2026-04-14T10:00:00",
        rawTranscript: String? = nil,
        formattedNotes: String = "## Raw Transcript\nsynthetic summary text",
        wordCount: Int = 42
    ) -> MeetingRecord {
        MeetingRecord(
            id: id,
            title: title,
            startTime: startTime,
            durationSeconds: 1800,
            rawTranscript: rawTranscript ?? syntheticTranscript,
            formattedNotes: formattedNotes,
            wordCount: wordCount,
            folderID: nil,
            selectedTemplateName: "Default",
            selectedTemplateKind: .builtin
        )
    }

    private func makeTemporaryDirectory() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-name-export-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}
