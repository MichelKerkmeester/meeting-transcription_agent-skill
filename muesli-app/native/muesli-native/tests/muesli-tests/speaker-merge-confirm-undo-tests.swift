// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Merge Confirm Undo Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore

/// A name the user confirmed for the merged person is a decision made after the
/// merge, so undoing the merge leaves that name where the user put it while every
/// other row returns to the person it came from.
@Suite("Speaker merge undo after a confirmation", .serialized)
struct SpeakerMergeConfirmUndoTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-merge-confirm-undo-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore, title: String) throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
    }

    /// Two people who share one contact key are the duplicate a merge resolves.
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
                emailAddress: "shared-contact-key"
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    /// Both labels that a merge moves carry a stored print, so the undo has to put
    /// prints back as well as names.
    private func storePrints(in store: DictationStore, meetingID: Int64) throws {
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: basisVector(at: 0),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                speakerKey: "system:2",
                embedding: basisVector(at: 1),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
        ])
    }

    private func confirm(
        labels: [String],
        for personID: String,
        in store: DictationStore,
        meetingID: Int64
    ) throws {
        for label in labels {
            try store.confirmSpeaker(
                meetingID: meetingID,
                route: .system,
                label: label,
                personID: personID
            )
        }
    }

    private func undoLastMerge(in store: DictationStore) throws {
        try store.undoMeetingPeopleMerge(id: try #require(store.meetingPeopleMergeHistory().first?.id))
    }

    private func assignment(
        for label: String,
        in store: DictationStore,
        meetingID: Int64
    ) throws -> SpeakerAssignment {
        let rows = try store.speakerAssignments(meetingID: meetingID)
        return try #require(rows.first { $0.speakerLabel == label })
    }

    private func voiceprint(
        for label: String,
        in store: DictationStore,
        meetingID: Int64
    ) throws -> SpeakerVoiceprint {
        let rows = try store.speakerVoiceprints(meetingID: meetingID)
        return try #require(rows.first { $0.speakerLabel == label })
    }

    @Test("a label confirmed after the merge stays on the merged person")
    func labelConfirmedAfterTheMergeStaysOnTheMergedPerson() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-a",
            name: "person-a"
        )
        let target = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-b",
            name: "person-b"
        )
        try storePrints(in: store, meetingID: meetingID)
        try confirm(labels: ["Speaker 1", "Speaker 2"], for: source, in: store, meetingID: meetingID)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        #expect(try voiceprint(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        #expect(try assignment(for: "Speaker 2", in: store, meetingID: meetingID).personID == target)
        #expect(try voiceprint(for: "Speaker 2", in: store, meetingID: meetingID).personID == target)

        // The user answers the merged person's first label once the merge is in place.
        try confirm(labels: ["Speaker 1"], for: target, in: store, meetingID: meetingID)
        try undoLastMerge(in: store)

        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        #expect(try voiceprint(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        #expect(try assignment(for: "Speaker 2", in: store, meetingID: meetingID).personID == source)
        #expect(try voiceprint(for: "Speaker 2", in: store, meetingID: meetingID).personID == source)
    }

    @Test("an earlier confirmation does not block a later merge undo")
    func earlierConfirmationDoesNotBlockALaterMergeUndo() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-a",
            name: "person-a"
        )
        let target = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-b",
            name: "person-b"
        )
        try storePrints(in: store, meetingID: meetingID)
        try confirm(labels: ["Speaker 1", "Speaker 2"], for: source, in: store, meetingID: meetingID)

        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        #expect(try voiceprint(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        #expect(try assignment(for: "Speaker 2", in: store, meetingID: meetingID).personID == target)
        #expect(try voiceprint(for: "Speaker 2", in: store, meetingID: meetingID).personID == target)
        try undoLastMerge(in: store)

        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == source)
        #expect(try voiceprint(for: "Speaker 1", in: store, meetingID: meetingID).personID == source)

        let nestedStore = try makeStore()
        let nestedMeetingID = try makeMeeting(in: nestedStore, title: "nested")
        let personA = try makePerson(
            in: nestedStore,
            meetingID: nestedMeetingID,
            identifier: "contact:person-a",
            name: "person-a"
        )
        let personB = try makePerson(
            in: nestedStore,
            meetingID: nestedMeetingID,
            identifier: "contact:person-b",
            name: "person-b"
        )
        let personC = try makePerson(
            in: nestedStore,
            meetingID: nestedMeetingID,
            identifier: "contact:person-c",
            name: "person-c"
        )
        try storePrints(in: nestedStore, meetingID: nestedMeetingID)
        try confirm(
            labels: ["Speaker 1", "Speaker 2"],
            for: personA,
            in: nestedStore,
            meetingID: nestedMeetingID
        )
        try nestedStore.mergeMeetingPeople(targetID: personB, sourceID: personA)
        #expect(try assignment(for: "Speaker 1", in: nestedStore, meetingID: nestedMeetingID).personID == personB)
        #expect(try voiceprint(for: "Speaker 1", in: nestedStore, meetingID: nestedMeetingID).personID == personB)
        #expect(try assignment(for: "Speaker 2", in: nestedStore, meetingID: nestedMeetingID).personID == personB)
        #expect(try voiceprint(for: "Speaker 2", in: nestedStore, meetingID: nestedMeetingID).personID == personB)
        try confirm(
            labels: ["Speaker 1"],
            for: personB,
            in: nestedStore,
            meetingID: nestedMeetingID
        )
        // The second merge carries the label the user confirmed for the first merge's target.
        try nestedStore.mergeMeetingPeople(targetID: personC, sourceID: personB)
        #expect(try assignment(for: "Speaker 1", in: nestedStore, meetingID: nestedMeetingID).personID == personC)
        #expect(try voiceprint(for: "Speaker 1", in: nestedStore, meetingID: nestedMeetingID).personID == personC)
        #expect(try assignment(for: "Speaker 2", in: nestedStore, meetingID: nestedMeetingID).personID == personC)
        #expect(try voiceprint(for: "Speaker 2", in: nestedStore, meetingID: nestedMeetingID).personID == personC)

        try undoLastMerge(in: nestedStore)
        try undoLastMerge(in: nestedStore)

        #expect(try assignment(for: "Speaker 1", in: nestedStore, meetingID: nestedMeetingID).personID == personB)
        #expect(try voiceprint(for: "Speaker 1", in: nestedStore, meetingID: nestedMeetingID).personID == personB)
        #expect(try assignment(for: "Speaker 2", in: nestedStore, meetingID: nestedMeetingID).personID == personA)
        #expect(try voiceprint(for: "Speaker 2", in: nestedStore, meetingID: nestedMeetingID).personID == personA)
    }
}
