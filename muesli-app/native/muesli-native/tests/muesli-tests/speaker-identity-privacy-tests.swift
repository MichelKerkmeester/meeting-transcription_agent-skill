// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Identity Privacy Tests
// ───────────────────────────────────────────────────────────────
import CloudKit
import Foundation
import Testing
import MuesliCore
@testable import MuesliCLI
@testable import MuesliNativeApp

// Column names that belong to the local voice print tables alone.
private let voiceFieldWords: [String] = [
    "embedding",
    "voiceprint",
    "speaker_key",
    "speakerKey",
    "speech_seconds",
    "speechSeconds",
    "model_key",
    SpeakerVoiceprintModel.currentKey,
    "meeting_speaker_",
]

@Suite("Speaker identity privacy")
struct SpeakerIdentityPrivacyTests {
    private struct Marker {
        let value: String
        let description: String
    }

    private struct PrivacyFixture {
        let store: DictationStore
        let meetingID: Int64
        let vectorBytes: [Data]
        let markers: [Marker]

        // A voice print is biometric data, so any marker in an outward text
        // means a local vector escaped that surface.
        func assertNoVoiceData(_ text: String, _ surface: String) {
            for marker in markers {
                #expect(!text.contains(marker.value), "\(surface) leaks \(marker.description)")
            }
        }

        func assertNoVectorBytes(_ data: Data, _ surface: String) {
            for bytes in vectorBytes {
                #expect(data.range(of: bytes) == nil, "\(surface) carries stored vector bytes")
            }
        }
    }

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-identity-privacy-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makePerson(
        in store: DictationStore,
        meetingID: Int64,
        identifier: String,
        name: String
    ) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: identifier,
                displayName: name,
                emailAddress: nil
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    private func syntheticVector() -> [Float] {
        (0..<SpeakerVoiceprintModel.dimension).map { Float($0 % 7 + 1) * 0.0123457 }
    }

    private func vectorBytes(of vector: [Float]) -> Data {
        vector.withUnsafeBufferPointer { Data(buffer: $0) }
    }

    // Every textual shape a leaked vector could take: encoded bytes, a truncated
    // encoding, a hex dump, the first values as text, and the local field names.
    // Each stored print contributes its own markers, because a leak carries
    // whichever vector the surface reached.
    private func markers(for vectors: [[Float]]) -> [Marker] {
        var markers: [Marker] = []
        var seen = Set<String>()
        func add(_ value: String, _ description: String) {
            guard !value.isEmpty, seen.insert(value).inserted else { return }
            markers.append(Marker(value: value, description: description))
        }
        for (index, vector) in vectors.enumerated() {
            let label = "stored vector \(index + 1)"
            let bytes = vectorBytes(of: vector)
            let base64 = bytes.base64EncodedString()
            let hexPrefix = bytes.prefix(32).map { String(format: "%02x", Int($0)) }.joined()
            add(base64, "the \(label) encoded as base64")
            add(String(base64.prefix(24)), "a truncated encoding of the \(label)")
            add(hexPrefix, "the \(label) as hex bytes")
            for valueIndex in 0..<min(3, vector.count) {
                add(String(vector[valueIndex]), "a value of the \(label)")
            }
        }
        for word in voiceFieldWords {
            add(word, "the field name \(word)")
        }
        return markers
    }

    private func makeFixture() throws -> PrivacyFixture {
        let store = try makeStore()
        let startedAt = Date(timeIntervalSince1970: 1_775_000_000)
        let meetingID = try store.insertMeeting(
            title: "Synthetic Meeting",
            calendarEventID: nil,
            startTime: startedAt,
            endTime: startedAt.addingTimeInterval(120),
            rawTranscript: "[10:00:00] Speaker 1: Synthetic line one.\n[10:00:05] Speaker 2: Synthetic line two.",
            formattedNotes: "## Summary\nSynthetic notes.",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let vector = syntheticVector()
        let reversedVector = Array(vector.reversed())
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "person-a",
            name: "person-a"
        )
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: vector,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                speakerKey: "system:2",
                embedding: reversedVector,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: personID,
                score: 0.55,
                source: .voice,
                state: .suggested
            )
        )
        try store.addSpeakerRejection(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 2",
            personID: personID
        )

        // The absence checks only mean something while both stored prints exist
        // and differ, so the markers cover two distinct byte patterns.
        let stored = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(stored.count == 2)
        let first = try #require(stored.first { $0.speakerLabel == "Speaker 1" })
        let second = try #require(stored.first { $0.speakerLabel == "Speaker 2" })
        let storedVectors = [first.embedding, second.embedding]
        #expect(storedVectors[0] == vector)
        #expect(storedVectors[1] == reversedVector)
        #expect(storedVectors[0] != storedVectors[1])

        return PrivacyFixture(
            store: store,
            meetingID: meetingID,
            vectorBytes: storedVectors.map { vectorBytes(of: $0) },
            markers: markers(for: storedVectors)
        )
    }

    @Test("sync record carries no voice data")
    func syncRecordCarriesNoVoiceData() throws {
        let fixture = try makeFixture()
        let record = try #require(try fixture.store.textRecordsNeedingSync().first { $0.kind == .meeting })

        let data = try JSONEncoder().encode(record)
        let text = try #require(String(data: data, encoding: .utf8))
        fixture.assertNoVoiceData(text, "sync record")
        fixture.assertNoVectorBytes(data, "sync record")

        let cloud = MuesliICloudSyncEngine.syncZoneCloudRecord(from: record)
        for key in cloud.allKeys() {
            let lowered = key.lowercased()
            for word in voiceFieldWords {
                #expect(!lowered.contains(word.lowercased()), "sync record field name carries \(word)")
            }
            fixture.assertNoVoiceData(String(describing: cloud[key]), "sync record field \(key)")
        }
    }

    @Test("markdown export carries no voice data")
    func markdownExportCarriesNoVoiceData() throws {
        let fixture = try makeFixture()
        let record = try #require(try fixture.store.meeting(id: fixture.meetingID))

        // A saved label reaches an export only through the name read, so the export
        // is checked with the name this save records.
        let second = try makePerson(
            in: fixture.store,
            meetingID: fixture.meetingID,
            identifier: "person-b",
            name: "person-b"
        )
        try fixture.store.confirmSpeaker(
            meetingID: fixture.meetingID,
            route: .system,
            label: "Speaker 2",
            personID: second
        )
        let names = try fixture.store.speakerDisplayNames(meetingID: fixture.meetingID)
        #expect(names["Speaker 1"] == "person-a")
        #expect(names["Speaker 2"] == "person-b")

        for content in MeetingExportContent.allCases {
            let markdown = MeetingExporter.buildMarkdown(meeting: record, content: content, speakerNames: names)
            // The named export is the text a leak would carry, so the absence checks
            // run beside lines that show both names reached the document.
            if content == .transcript || content == .fullMeeting {
                #expect(markdown.contains("[10:00:00] person-a: Synthetic line one."))
                #expect(markdown.contains("[10:00:05] person-b: Synthetic line two."))
            }
            fixture.assertNoVoiceData(markdown, "markdown export \(content.rawValue)")
        }
    }

    @Test("CLI JSON carries no voice data")
    func cliJSONCarriesNoVoiceData() throws {
        let fixture = try makeFixture()
        let record = try #require(try fixture.store.meeting(id: fixture.meetingID))
        let payloads: [(String, Data)] = [
            ("CLI list row", try JSONEncoder().encode(MeetingListRow(record))),
            ("CLI detail payload", try JSONEncoder().encode(MeetingDetailPayload(record))),
        ]

        for (surface, data) in payloads {
            let text = try #require(String(data: data, encoding: .utf8))
            fixture.assertNoVoiceData(text, surface)
            fixture.assertNoVectorBytes(data, surface)
        }
    }

    @Test("summary prompt carries no voice data")
    func summaryPromptCarriesNoVoiceData() throws {
        let fixture = try makeFixture()
        let record = try #require(try fixture.store.meeting(id: fixture.meetingID))

        // The summary reads its transcript through the naming input, so the prompt
        // is checked with the names a real request carries.
        let transcript = SpeakerNameSummaryInput.transcript(
            record.rawTranscript,
            meetingID: fixture.meetingID,
            store: fixture.store
        )
        let prompt = MeetingSummaryClient.summaryUserPrompt(
            transcript: transcript,
            meetingTitle: record.title
        )
        // Without the transcript line the absence checks below prove nothing.
        #expect(prompt.contains("Synthetic line one"))
        #expect(prompt.contains("person-a"))
        fixture.assertNoVoiceData(prompt, "summary prompt")
    }

    @Test("insights payload carries no voice data")
    func insightsPayloadCarriesNoVoiceData() throws {
        let fixture = try makeFixture()
        let snapshot = try fixture.store.insightsSnapshot(range: .allTime, now: Date())

        let data = try JSONEncoder().encode(snapshot)
        let text = try #require(String(data: data, encoding: .utf8))
        fixture.assertNoVoiceData(text, "insights payload")
        fixture.assertNoVectorBytes(data, "insights payload")
    }

    @Test("the meeting transcript holds labels only")
    func transcriptHoldsLabelsOnly() throws {
        let fixture = try makeFixture()
        let record = try #require(try fixture.store.meeting(id: fixture.meetingID))

        fixture.assertNoVoiceData(record.rawTranscript, "meeting transcript")
        #expect(record.rawTranscript.contains("Speaker 1"))

        // A second name for the same label is a rename, so the save that follows
        // it must still store the label and leave the name to the reader.
        let renamedID = try makePerson(
            in: fixture.store,
            meetingID: fixture.meetingID,
            identifier: "person-b",
            name: "person-b"
        )
        try fixture.store.confirmSpeaker(
            meetingID: fixture.meetingID,
            route: .system,
            label: "Speaker 1",
            personID: renamedID
        )
        let names = try fixture.store.speakerDisplayNames(meetingID: fixture.meetingID)
        #expect(names["Speaker 1"] == "person-b")

        try fixture.store.updateMeetingTranscript(id: fixture.meetingID, rawTranscript: record.rawTranscript)
        let resaved = try #require(try fixture.store.meeting(id: fixture.meetingID))
        #expect(resaved.rawTranscript.contains("Speaker 1"))
        #expect(!resaved.rawTranscript.contains("person-b"))
        fixture.assertNoVoiceData(resaved.rawTranscript, "resaved meeting transcript")

        try fixture.store.updateMeetingTranscriptAndSummary(
            id: fixture.meetingID,
            rawTranscript: record.rawTranscript,
            formattedNotes: record.formattedNotes,
            selectedTemplateID: "synthetic-template",
            selectedTemplateName: "Synthetic Template",
            selectedTemplateKind: .auto,
            selectedTemplatePrompt: "Synthetic prompt"
        )
        let completed = try #require(try fixture.store.meeting(id: fixture.meetingID))
        #expect(completed.rawTranscript.contains("Speaker 1"))
        #expect(!completed.rawTranscript.contains("person-b"))
        fixture.assertNoVoiceData(completed.rawTranscript, "completed meeting transcript")
    }
}
