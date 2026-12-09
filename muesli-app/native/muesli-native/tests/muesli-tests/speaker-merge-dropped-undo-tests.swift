// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Merge Dropped Undo Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
@testable import MuesliCore

/// A merge moves a dropped name onto the target, so undoing the merge has to
/// put the name back with the person the user dropped it for.
@MainActor
@Suite("Speaker merge undo of dropped names")
struct SpeakerMergeDroppedUndoTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-merge-dropped-undo-\(UUID().uuidString).db")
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
        name: String
    ) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:\(name)",
                displayName: name,
                emailAddress: "shared-contact-key"
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    /// A re-transcription that could not place a confirmed person records the name
    /// it dropped, so the entry waits for the user.
    private func recordDroppedNames(
        _ personIDs: [String],
        meetingID: Int64,
        store: DictationStore
    ) throws {
        try store.replaceSpeakerRows(
            meetingID: meetingID,
            prints: [],
            assignments: [],
            rejections: [],
            droppedPersonIDs: personIDs
        )
    }

    private func undoLastMerge(in store: DictationStore) throws {
        try store.undoMeetingPeopleMerge(id: try #require(store.meetingPeopleMergeHistory().first?.id))
    }

    private func droppedPeople(meetingID: Int64, store: DictationStore) throws -> Set<String> {
        Set(try store.droppedSpeakerNames(meetingID: meetingID).map(\.personID))
    }

    /// Counts the merge journal rows in the file itself, because the store keeps
    /// them internal and offers no reader for a merge that is still undoable.
    private func mergeJournalRowCount(in store: DictationStore) throws -> Int32 {
        var db: OpaquePointer?
        let openStatus = sqlite3_open_v2(store.resolvedDatabaseURL.path, &db, SQLITE_OPEN_READONLY, nil)
        try #require(openStatus == SQLITE_OK)
        defer { sqlite3_close(db) }
        var statement: OpaquePointer?
        let sql = "SELECT COUNT(*) FROM meeting_people_merge_dropped_names"
        let prepareStatus = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        try #require(prepareStatus == SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        let stepStatus = sqlite3_step(statement)
        try #require(stepStatus == SQLITE_ROW)
        return sqlite3_column_int(statement, 0)
    }

    @Test("Undoing a merge moves a dropped name back to the source person")
    func undoingAMergeMovesADroppedNameBack() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let personA = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let personB = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try recordDroppedNames([personA], meetingID: meetingID, store: store)

        try store.mergeMeetingPeople(targetID: personB, sourceID: personA)
        #expect(try droppedPeople(meetingID: meetingID, store: store) == Set([personB]))

        try undoLastMerge(in: store)
        #expect(try droppedPeople(meetingID: meetingID, store: store) == Set([personA]))
    }

    @Test("Undoing a merge gives both people back their own dropped names")
    func undoingAMergeGivesBothPeopleBackTheirNames() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let personA = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let personB = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try recordDroppedNames([personA, personB], meetingID: meetingID, store: store)
        #expect(try droppedPeople(meetingID: meetingID, store: store) == Set([personA, personB]))

        try store.mergeMeetingPeople(targetID: personB, sourceID: personA)
        #expect(try droppedPeople(meetingID: meetingID, store: store) == Set([personB]))

        try undoLastMerge(in: store)
        #expect(try droppedPeople(meetingID: meetingID, store: store) == Set([personA, personB]))
    }

    @Test("Undoing a merge leaves a dismissed dropped name dismissed")
    func undoingAMergeLeavesADismissedNameDismissed() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let personA = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let personB = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try recordDroppedNames([personA], meetingID: meetingID, store: store)
        try store.mergeMeetingPeople(targetID: personB, sourceID: personA)

        try store.dismissDroppedSpeakerName(meetingID: meetingID, personID: personB)
        try undoLastMerge(in: store)

        #expect(try store.droppedSpeakerNames(meetingID: meetingID).isEmpty)
    }

    @Test("Undoing a merge returns the source's own dropped name after the target's was dismissed")
    func undoingAMergeReturnsTheSourceNameAfterADismissal() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let personA = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let personB = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try recordDroppedNames([personA, personB], meetingID: meetingID, store: store)
        try store.mergeMeetingPeople(targetID: personB, sourceID: personA)

        try store.dismissDroppedSpeakerName(meetingID: meetingID, personID: personB)
        try undoLastMerge(in: store)

        #expect(try droppedPeople(meetingID: meetingID, store: store) == Set([personA]))
    }

    @Test("Deleting a meeting removes the merged dropped name record")
    func deletingAMeetingRemovesTheMergedDroppedNameRecord() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let personA = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let personB = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try recordDroppedNames([personA], meetingID: meetingID, store: store)
        try store.mergeMeetingPeople(targetID: personB, sourceID: personA)
        // The merge journals the entry it moves, so this count is what the delete
        // below has to take to zero.
        #expect(try mergeJournalRowCount(in: store) == 1)

        try store.deleteMeeting(id: meetingID)
        #expect(try mergeJournalRowCount(in: store) == 0)

        try undoLastMerge(in: store)

        #expect(try mergeJournalRowCount(in: store) == 0)
        #expect(try store.droppedSpeakerNames(meetingID: meetingID).isEmpty)
    }
}
