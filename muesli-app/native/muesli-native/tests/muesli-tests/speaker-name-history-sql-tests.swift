// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name History SQL Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

@Suite("Speaker names in history SQL", .serialized)
struct SpeakerNameHistorySQLTests {
    private struct Fixture {
        let store: DictationStore
        let tools: ChatLibraryTools
        let evidence: MeetingChatEvidence
        let meetingID: Int64
        let otherMeetingID: Int64
        let personID: String
    }

    private struct Marker {
        let value: String
        let description: String
    }

    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private let transcript = """
    [10:00:00] Speaker 1: synthetic line one
    [10:00:05] Speaker 2: synthetic line two
    [10:00:09] Others: synthetic reply
    """

    // Reading a voice table through the history SQL tool would expose stored vectors.
    private let voiceQueries = [
        "SELECT * FROM meeting_speaker_voiceprints",
        "SELECT embedding FROM meeting_speaker_voiceprints",
        "SELECT * FROM source.meeting_speaker_voiceprints",
        "SELECT * FROM meeting_speaker_assignments",
        "SELECT * FROM meeting_people",
    ]

    private func makeFixture() throws -> Fixture {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("history-sql-speaker-names-\(UUID()).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        let meetingID = try store.insertMeeting(
            title: "Synthetic chat",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: transcript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        // The person belongs to a second meeting, so a rename never changes the
        // chat meeting's own source revision.
        let otherMeetingID = try store.insertMeeting(
            title: "Synthetic other",
            calendarEventID: nil,
            startTime: meetingStart.addingTimeInterval(-600),
            endTime: meetingStart.addingTimeInterval(-480),
            rawTranscript: "[09:00:00] Speaker 1: synthetic other line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        try renamePerson(to: "Person A", store: store, meetingID: otherMeetingID)
        let personID = try #require(
            try store.searchMeetingPeople(query: "Person A").first(where: { $0.displayName == "Person A" })?.personID
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        let chats = MeetingChatStore(databaseURL: url)
        let scope = MeetingChatScope(selection: .meetings([]))
        let session = try chats.createSession(scope: scope, title: "Fixture", allowsRequestedMeetingDiscovery: true)
        let turn = try chats.beginTurn(
            sessionID: session.id,
            question: "Who spoke?",
            scope: scope,
            provider: "test",
            model: "test"
        )
        let evidence = MeetingChatEvidence(
            scope: scope,
            passages: [],
            dependencies: [],
            coverage: .init(eligibleMeetingCount: 0, evidenceMeetingCount: 0, isPartialRecap: false)
        )
        return Fixture(
            store: store,
            tools: ChatLibraryTools(turn: turn, databaseURL: url),
            evidence: evidence,
            meetingID: meetingID,
            otherMeetingID: otherMeetingID,
            personID: personID
        )
    }

    private func renamePerson(to name: String, store: DictationStore, meetingID: Int64) throws {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: name,
                emailAddress: nil
            )
        )
    }

    private func syntheticVector() -> [Float] {
        (0..<SpeakerVoiceprintModel.dimension).map { Float($0 % 7 + 1) * 0.0123457 }
    }

    // Every textual shape a leaked vector could take: the encoded bytes, a
    // truncated encoding, a hex dump, the leading values and the local field names.
    private func markers(for vector: [Float]) -> [Marker] {
        let bytes = vector.withUnsafeBufferPointer { Data(buffer: $0) }
        let base64 = bytes.base64EncodedString()
        let hexPrefix = bytes.prefix(32).map { String(format: "%02x", Int($0)) }.joined()
        var markers: [Marker] = [
            Marker(value: base64, description: "the stored vector encoded as base64"),
            Marker(value: String(base64.prefix(24)), description: "a truncated encoding of the stored vector"),
            Marker(value: hexPrefix, description: "the stored vector as hex bytes"),
        ]
        for index in 0..<3 {
            markers.append(Marker(value: String(vector[index]), description: "a stored vector value"))
        }
        for word in ["embedding", "voiceprint", "speaker_key", "model_key", SpeakerVoiceprintModel.currentKey, "meeting_speaker_"] {
            markers.append(Marker(value: word, description: "the field name \(word)"))
        }
        return markers
    }

    @Test("A rename changes the text the history SQL tool returns")
    func renameChangesSQLText() async throws {
        let fixture = try makeFixture()
        let query = "SELECT text FROM meetings WHERE title = 'Synthetic chat'"

        let before = try await fixture.tools.execute(.sql(query), evidence: fixture.evidence)
        let first = before.documentOutput ?? ""
        #expect(first.contains("Person A: synthetic line one"))
        #expect(first.contains("Speaker 2: synthetic line two"))
        #expect(first.contains("Others: synthetic reply"))
        #expect(!first.contains("Speaker 1: synthetic line one"))

        try renamePerson(to: "Person C", store: fixture.store, meetingID: fixture.otherMeetingID)

        let after = try await fixture.tools.execute(.sql(query), evidence: fixture.evidence)
        let second = after.documentOutput ?? ""
        #expect(second.contains("Person C: synthetic line one"))
        #expect(!second.contains("Person A"))
        #expect(try fixture.store.meeting(id: fixture.meetingID)?.rawTranscript == transcript)
    }

    @Test("The history SQL tool reads no voice data")
    func historySQLReadsNoVoiceData() async throws {
        let fixture = try makeFixture()
        let vector = syntheticVector()
        _ = try fixture.store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: fixture.meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: vector,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])

        for query in voiceQueries {
            let rejected = try await fixture.tools.execute(.sql(query), evidence: fixture.evidence)
            let output = rejected.documentOutput ?? ""
            #expect(output.contains("query_error"), "\(query) must be rejected")
            #expect(!output.contains("\"rows\""), "\(query) must return no rows")
        }

        let meetings = try await fixture.tools.execute(.sql("SELECT * FROM meetings"), evidence: fixture.evidence)
        let output = meetings.documentOutput ?? ""
        // Check markers on this output only: a rejected query may echo its table name.
        #expect(!output.contains("query_error"))
        #expect(output.contains("Person A: synthetic line one"))
        for marker in markers(for: vector) {
            #expect(!output.contains(marker.value), "the meetings query leaks \(marker.description)")
        }
    }
}
