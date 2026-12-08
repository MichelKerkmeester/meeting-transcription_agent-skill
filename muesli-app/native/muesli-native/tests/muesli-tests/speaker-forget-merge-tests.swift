// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Forget Merge Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
@testable import MuesliCore

@Suite("Speaker forget and merge", .serialized)
struct SpeakerForgetMergeTests {
    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-forget-merge-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore, title: String = "Speakers") throws -> Int64 {
        let start = Date(timeIntervalSince1970: 1_775_000_000)
        return try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(120),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
    }

    private func makePerson(
        in store: DictationStore,
        meetingID: Int64,
        identifier: String,
        name: String,
        email: String? = nil
    ) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: identifier,
                displayName: name,
                emailAddress: email
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    @Test("Forgetting all voices keeps the merge journal of a confirmed name")
    func forgetAllVoicesKeepsConfirmedNameMergeJournal() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        // A shared contact key is what makes two people merge candidates.
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:a",
            name: "Person A",
            email: "shared-contact-key"
        )
        let personB = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:b",
            name: "Person B",
            email: "shared-contact-key"
        )

        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        try store.mergeMeetingPeople(targetID: personB, sourceID: personA)
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 1"] == "Person B")

        try store.forgetAllVoices()
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 1"] == "Person B")

        try store.undoMeetingPeopleMerge(id: try #require(store.meetingPeopleMergeHistory().first?.id))
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 1"] == "Person A")
    }
}
