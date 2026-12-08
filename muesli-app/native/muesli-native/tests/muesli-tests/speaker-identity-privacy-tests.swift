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
        let vector: [Float]
        let vectorBytes: Data
        let markers: [Marker]

        // A voice print is biometric data, so any marker in an outward text
        // means the local vector escaped that surface.
        func assertNoVoiceData(_ text: String, _ surface: String) {
            for marker in markers {
                #expect(!text.contains(marker.value), "\(surface) leaks \(marker.description)")
            }
        }

        func assertNoVectorBytes(_ data: Data, _ surface: String) {
            #expect(data.range(of: vectorBytes) == nil, "\(surface) carries the stored vector bytes")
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
    private func markers(for vector: [Float]) -> [Marker] {
        let bytes = vectorBytes(of: vector)
        let base64 = bytes.base64EncodedString()
        let hexPrefix = bytes.prefix(32).map { String(format: "%02x", Int($0)) }.joined()
        var markers: [Marker] = [
            Marker(value: base64, description: "the stored vector encoded as base64"),
            Marker(value: String(base64.prefix(24)), description: "a truncated encoding of the stored vector"),
            Marker(value: hexPrefix, description: "the stored vector as hex bytes"),
        ]
        for index in 0..<min(3, vector.count) {
            markers.append(Marker(value: String(vector[index]), description: "a stored vector value"))
        }
        for word in voiceFieldWords {
            markers.append(Marker(value: word, description: "the field name \(word)"))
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
                embedding: Array(vector.reversed()),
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

        // The absence checks only mean something while the vectors really exist.
        let stored = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(stored.count == 2)
        let first = try #require(stored.first { $0.speakerLabel == "Speaker 1" })
        #expect(first.embedding == vector)

        return PrivacyFixture(
            store: store,
            meetingID: meetingID,
            vector: vector,
            vectorBytes: vectorBytes(of: vector),
            markers: markers(for: vector)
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

        for content in MeetingExportContent.allCases {
            let markdown = MeetingExporter.buildMarkdown(meeting: record, content: content)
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

        let prompt = MeetingSummaryClient.summaryUserPrompt(
            transcript: record.rawTranscript,
            meetingTitle: record.title
        )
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
    }
}
