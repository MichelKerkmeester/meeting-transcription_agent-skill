// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Summary Input Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Speaker name summary input")
struct SpeakerNameSummaryInputTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    // The stored transcript keeps generic labels; only the summary copy is
    // resolved, so no person name is ever written into the recording record.
    private let rawTranscript = "[10:00:01] Speaker 1: synthetic line one\n[10:00:02] Speaker 2: synthetic line two\n[10:00:03] You: synthetic reply"

    private let appliedTranscript = """
    [10:00:01] Person A: synthetic line one
    [10:00:02] Speaker 2: synthetic line two
    [10:00:03] You: synthetic reply
    """

    private func makeDatabaseURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-summary-input-\(UUID().uuidString).db")
    }

    private func makeStore() throws -> DictationStore {
        let store = DictationStore(databaseURL: makeDatabaseURL())
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore, title: String = "Speakers") throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: rawTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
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

    @Test("An applied name resolves at the start of its line")
    func appliedNameResolves() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let result = SpeakerNameSummaryInput.transcript(rawTranscript, meetingID: meetingID, store: store)

        #expect(result == appliedTranscript)
    }

    @Test("A suggested name stays out of the transcript")
    func suggestedNameDoesNotResolve() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personB = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b", name: "Person B")
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: personB,
                score: 0.55,
                source: .voice,
                state: .suggested
            )
        )

        // The row must be waiting for review, so the plain text below is the
        // suggestion being held back rather than a suggestion never stored.
        let suggestion = try #require(
            try store.speakerAssignments(meetingID: meetingID)
                .first { $0.speakerLabel == "Speaker 2" && $0.state == .suggested }
        )
        #expect(suggestion.personID == personB)

        let result = SpeakerNameSummaryInput.transcript(rawTranscript, meetingID: meetingID, store: store)

        #expect(result == rawTranscript)
        #expect(!result.contains("Person B"))
    }

    @Test("A store error returns the plain transcript")
    func storeErrorReturnsPlainTranscript() throws {
        // A store that reads shows the name this transcript would carry, so the
        // plain text below is a failed read and not an empty name map.
        let readable = try makeStore()
        let meetingID = try makeMeeting(in: readable)
        let personA = try makePerson(in: readable, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try readable.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        #expect(try readable.speakerDisplayNames(meetingID: meetingID) == ["Speaker 1": "Person A"])
        #expect(SpeakerNameSummaryInput.transcript(rawTranscript, meetingID: meetingID, store: readable)
            == appliedTranscript)

        // A database that never migrated has no speaker tables, so the name
        // read throws and the summary still receives its transcript.
        let store = DictationStore(databaseURL: makeDatabaseURL())

        let result = SpeakerNameSummaryInput.transcript(rawTranscript, meetingID: 1, store: store)

        #expect(result == rawTranscript)
        #expect(result != appliedTranscript)
    }

    @Test("No assignments leaves the input byte for byte")
    func emptyAssignmentsReturnInput() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)

        let result = SpeakerNameSummaryInput.transcript(rawTranscript, meetingID: meetingID, store: store)

        #expect(result == rawTranscript)
        #expect(Array(result.utf8) == Array(rawTranscript.utf8))
    }

    @Test("Removing an assignment reaches the next call")
    func removedAssignmentReachesNextCall() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        let beforeRemoval = SpeakerNameSummaryInput.transcript(rawTranscript, meetingID: meetingID, store: store)
        #expect(beforeRemoval == appliedTranscript)

        try store.deleteSpeakerAssignment(meetingID: meetingID, route: .system, label: "Speaker 1")
        let result = SpeakerNameSummaryInput.transcript(rawTranscript, meetingID: meetingID, store: store)

        #expect(result == rawTranscript)
    }

    @Test("No voice print vector reaches the summary input")
    func voiceprintStaysOutOfSummaryInput() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        var vector = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        vector[0] = 0.123456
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

        let result = SpeakerNameSummaryInput.transcript(rawTranscript, meetingID: meetingID, store: store)

        #expect(result == appliedTranscript)
        #expect(!result.contains("0.123456"))
        #expect(!result.contains("embedding"))
        #expect(!result.contains("voiceprint"))
    }
}
