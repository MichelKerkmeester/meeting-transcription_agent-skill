// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Export Tests
// ───────────────────────────────────────────────────────────────
import Foundation
@testable import MuesliCore
import Testing
@testable import MuesliNativeApp

// One textual shape a leaked voice vector would take in an exported file.
private struct ExportVoiceMarker {
    let value: String
    let label: String
}

// Column and model names that belong to the local voice print tables alone.
private let exportVoiceFieldWords: [String] = [
    "embedding",
    "voiceprint",
    "Voiceprint",
    "speaker_key",
    SpeakerVoiceprintModel.currentKey,
]

// Encoded bytes, a truncated encoding, a hex dump and the first values as text.
private func exportVoiceMarkers(for vector: [Float]) -> [ExportVoiceMarker] {
    let bytes = vector.withUnsafeBufferPointer { Data(buffer: $0) }
    let base64 = bytes.base64EncodedString()
    let hexPrefix = bytes.prefix(32).map { String(format: "%02x", Int($0)) }.joined()
    var markers = [
        ExportVoiceMarker(value: base64, label: "the stored vector encoded as base64"),
        ExportVoiceMarker(value: String(base64.prefix(24)), label: "a truncated encoding of the stored vector"),
        ExportVoiceMarker(value: hexPrefix, label: "the stored vector as hex bytes"),
    ]
    for index in 0..<min(3, vector.count) {
        markers.append(ExportVoiceMarker(value: String(vector[index]), label: "a stored vector value"))
    }
    return markers
}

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
            // The same call with one name gives a different document, so the two
            // empty forms above are compared against something that can differ.
            let withNames = MeetingExporter.buildMarkdown(meeting: meeting, content: content, speakerNames: speakerNames)
            #expect(withEmptyMap == withoutNames)
            #expect(withNames != withEmptyMap)
            #expect(withNames != withoutNames)
            #expect(withNames.contains("[00:00:10] Person A: synthetic answer"))
            // Two calls made from the same defaults can never disagree, so the stored
            // transcript is what shows an empty map left every label alone.
            let body = MeetingExportBranding.removingFooter(from: withEmptyMap)
            #expect(body.hasSuffix(meeting.rawTranscript))
            #expect(body.contains("[00:00:10] Speaker 1: synthetic answer"))
            #expect(!body.contains("Person A"))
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

        // The caller hands the export the names the store read returns, so the file
        // carries the name the store applied.
        let store = try makeStore()
        let meetingID = try store.insertMeeting(
            title: "Weekly Standup",
            calendarEventID: nil,
            startTime: Date(timeIntervalSince1970: 1_776_164_400),
            endTime: Date(timeIntervalSince1970: 1_776_166_200),
            rawTranscript: syntheticTranscript,
            formattedNotes: "## Raw Transcript\nsynthetic summary text",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let personID = try makePerson(in: store, meetingID: meetingID, name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        let names = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(names["Speaker 1"] == "Person A")
        let record = try store.meeting(id: meetingID)
        let meeting = try #require(record)

        let url = try #require(
            await exporter.performExport(meeting: meeting, config: config, speakerNames: names)?.first
        )

        #expect(url.pathExtension == "md")
        let written = try String(contentsOf: url, encoding: .utf8)
        #expect(written.contains("[00:00:10] Person A: synthetic answer"))
        #expect(!written.contains("[00:00:10] Speaker 1:"))
    }

    @Test("The automatic export keeps the generic label when no name is applied")
    func automaticExportKeepsGenericLabelWithoutAppliedName() async throws {
        let support = makeTemporaryDirectory()
        let destination = makeTemporaryDirectory()
        let exporter = MeetingMarkdownAutoExporter(supportDirectory: support)
        var config = AppConfig()
        config.autoExportMarkdownEnabled = true
        config.autoExportMarkdownFolderPath = destination.path
        config.autoExportMarkdownContent = MeetingExportContent.transcript.rawValue
        config.autoExportFileFormat = MeetingAutoExportFileFormat.markdown.rawValue

        let store = try makeStore()
        let meetingID = try store.insertMeeting(
            title: "Weekly Standup",
            calendarEventID: nil,
            startTime: Date(timeIntervalSince1970: 1_776_164_400),
            endTime: Date(timeIntervalSince1970: 1_776_166_200),
            rawTranscript: syntheticTranscript,
            formattedNotes: "## Raw Transcript\nsynthetic summary text",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let personID = try makePerson(in: store, meetingID: meetingID, name: "Person A")
        // A suggestion waits for review, so the same read must leave the label alone.
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: personID,
                source: .voice,
                state: .suggested
            )
        )
        let names = try store.speakerDisplayNames(meetingID: meetingID)
        let suggestion = try store.speakerAssignments(meetingID: meetingID)
            .first { $0.speakerLabel == "Speaker 1" }
        #expect(suggestion?.state == .suggested)
        #expect(names["Speaker 1"] == nil)
        let meeting = try #require(try store.meeting(id: meetingID))

        let url = try #require(
            await exporter.performExport(meeting: meeting, config: config, speakerNames: names)?.first
        )

        let written = try String(contentsOf: url, encoding: .utf8)
        #expect(written.contains("[00:00:10] Speaker 1: synthetic answer"))
        #expect(!written.contains("Person A"))
    }

    @Test("No voice vector or voice field text reaches an export")
    func noVoiceDataInExport() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-name-export-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        let meetingID = try store.insertMeeting(
            title: "Weekly Standup",
            calendarEventID: nil,
            startTime: Date(timeIntervalSince1970: 1_776_164_400),
            endTime: Date(timeIntervalSince1970: 1_776_166_200),
            rawTranscript: syntheticTranscript,
            formattedNotes: "## Raw Transcript\nsynthetic summary text",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let vector = (0..<SpeakerVoiceprintModel.dimension).map { Float($0 % 7 + 1) * 0.0123457 }
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: vector,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
        // The markers describe the bytes the store holds, so a leak of this print is
        // visible only while the print exists beside the meeting being exported.
        let stored = try #require(
            try store.speakerVoiceprints(meetingID: meetingID)
                .first(where: { $0.speakerLabel == "Speaker 1" })
        )
        #expect(stored.embedding.count == SpeakerVoiceprintModel.dimension)
        let record = try store.meeting(id: meetingID)
        let meeting = try #require(record)
        // Both the written vector and the bytes read back can appear in a leak.
        let markers = exportVoiceMarkers(for: vector) + exportVoiceMarkers(for: stored.embedding)

        for content in MeetingExportContent.allCases {
            let markdown = MeetingExporter.buildMarkdown(meeting: meeting, content: content, speakerNames: speakerNames)
            let body = MeetingExportBranding.removingFooter(from: markdown)
            // The applied name proves the export carries the transcript, so the absent
            // markers below are not the absence of everything.
            #expect(body.contains("[00:00:10] Person A: synthetic answer"))
            for marker in markers {
                #expect(!body.contains(marker.value), "the export leaks \(marker.label)")
            }
            for word in exportVoiceFieldWords {
                #expect(!markdown.contains(word), "the export leaks the field name \(word)")
            }
            #expect(!body.contains("AAAA"))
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

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-name-export-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makePerson(in store: DictationStore, meetingID: Int64, name: String) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "person-a",
                displayName: name,
                emailAddress: nil
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }
}
