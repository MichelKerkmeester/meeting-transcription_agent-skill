// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name History Batch Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Speaker names in history SQL over many meetings")
struct SpeakerNameHistoryBatchTests {
    private struct Fixture {
        let tools: ChatLibraryTools
        let evidence: MeetingChatEvidence
    }

    private struct QueryOutput: Decodable {
        let rows: [[String]]
    }

    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private let firstTranscript = """
    [10:00:00] Speaker 1: synthetic line one
    [10:00:05] Speaker 2: synthetic reply one
    """

    private let secondTranscript = """
    [11:00:00] Speaker 1: synthetic line two
    [11:00:05] Speaker 2: synthetic reply two
    """

    private let thirdTranscript = """
    [12:00:00] Speaker 1: synthetic line three
    [12:00:05] Speaker 2: synthetic reply three
    """

    private func makeFixture() throws -> Fixture {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("history-sql-speaker-name-batch-\(UUID()).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        let firstMeetingID = try store.insertMeeting(
            title: "Synthetic first",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: firstTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let secondMeetingID = try store.insertMeeting(
            title: "Synthetic second",
            calendarEventID: nil,
            startTime: meetingStart.addingTimeInterval(600),
            endTime: meetingStart.addingTimeInterval(720),
            rawTranscript: secondTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let thirdMeetingID = try store.insertMeeting(
            title: "Synthetic third",
            calendarEventID: nil,
            startTime: meetingStart.addingTimeInterval(1_200),
            endTime: meetingStart.addingTimeInterval(1_320),
            rawTranscript: thirdTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        // Each person joins one meeting, so the people are told apart by name
        // alone and no meeting shares a person with another.
        try store.attachMeetingParticipant(
            meetingID: firstMeetingID,
            participant: MeetingParticipantDraft(participantIdentifier: "contact:a", displayName: "Person A")
        )
        try store.attachMeetingParticipant(
            meetingID: secondMeetingID,
            participant: MeetingParticipantDraft(participantIdentifier: "contact:b", displayName: "Person B")
        )
        try store.attachMeetingParticipant(
            meetingID: thirdMeetingID,
            participant: MeetingParticipantDraft(participantIdentifier: "contact:c", displayName: "Person C")
        )
        let personA = try personID(named: "Person A", store: store)
        let personB = try personID(named: "Person B", store: store)
        let personC = try personID(named: "Person C", store: store)
        try store.confirmSpeaker(meetingID: firstMeetingID, route: .system, label: "Speaker 1", personID: personA)
        try store.confirmSpeaker(meetingID: secondMeetingID, route: .system, label: "Speaker 1", personID: personB)
        // A suggestion waits for review, so the third meeting keeps its label.
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: thirdMeetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: personC,
                score: 0.82,
                source: .voice,
                state: .suggested
            )
        )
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
        return Fixture(tools: ChatLibraryTools(turn: turn, databaseURL: url), evidence: evidence)
    }

    private func personID(named name: String, store: DictationStore) throws -> String {
        let match = try store.searchMeetingPeople(query: name).first { $0.displayName == name }
        return try #require(match?.personID)
    }

    @Test("one query names each meeting with its own people")
    func oneQueryNamesEachMeeting() async throws {
        let fixture = try makeFixture()
        let result = try await fixture.tools.execute(
            .sql("SELECT title, text FROM meetings ORDER BY title"),
            evidence: fixture.evidence
        )
        let output = result.documentOutput ?? ""
        #expect(!output.contains("query_error"))
        let rows = try JSONDecoder().decode(QueryOutput.self, from: Data(output.utf8)).rows
        var textByTitle: [String: String] = [:]
        for row in rows where row.count == 2 {
            textByTitle[row[0]] = row[1]
        }

        let first = try #require(textByTitle["Synthetic first"])
        #expect(first.contains("Person A: synthetic line one"))
        #expect(first.contains("Speaker 2: synthetic reply one"))
        #expect(!first.contains("Person B"))

        let second = try #require(textByTitle["Synthetic second"])
        #expect(second.contains("Person B: synthetic line two"))
        #expect(!second.contains("Person A"))

        let third = try #require(textByTitle["Synthetic third"])
        #expect(third.contains("Speaker 1: synthetic line three"))
        #expect(!third.contains("Person C"))
    }
}
