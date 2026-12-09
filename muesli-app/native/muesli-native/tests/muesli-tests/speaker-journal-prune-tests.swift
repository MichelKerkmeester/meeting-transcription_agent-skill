// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Journal Prune Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
@testable import MuesliCore

/// A people merge journals one row per assignment, print and rejection it moves,
/// and undoing the merge returns every journaled key that now holds the merge
/// target to the original person. A row that a later action removed must lose its
/// journal row, otherwise the undo takes a fresh name back with it.
@Suite("Speaker merge journal keys follow their rows", .serialized)
struct SpeakerJournalPruneTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private struct JournalEntry: Equatable {
        let kind: String
        let rowKey: String
    }

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-journal-prune-\(UUID().uuidString).db")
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

    /// The helper gives each person a separate contact identifier and one shared
    /// merge key value, which is the duplicate evidence a merge requires.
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

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    /// The matcher names a label without locking it, so a merge can move the row.
    private func applyVoiceName(
        _ personID: String,
        label: String,
        route: SpeakerAudioRoute = .system,
        batchID: String? = nil,
        in store: DictationStore,
        meetingID: Int64
    ) throws {
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: route,
                speakerLabel: label,
                personID: personID,
                source: .voice,
                state: .applied,
                batchID: batchID
            )
        )
    }

    /// One capture pass writes a print and the name it taught as one batch, so
    /// discarding the pass drops both together.
    private func captureVoice(
        _ personID: String,
        label: String,
        batchID: String,
        in store: DictationStore,
        meetingID: Int64
    ) throws {
        try store.insertSpeakerCapture(
            prints: [
                SpeakerVoiceprint(
                    meetingID: meetingID,
                    route: .system,
                    speakerLabel: label,
                    speakerKey: "system:1",
                    personID: personID,
                    embedding: basisVector(at: 0),
                    modelKey: SpeakerVoiceprintModel.currentKey,
                    speechSeconds: 12,
                    batchID: batchID
                )
            ],
            assignments: [
                SpeakerAssignment(
                    meetingID: meetingID,
                    route: .system,
                    speakerLabel: label,
                    personID: personID,
                    source: .voice,
                    state: .applied,
                    batchID: batchID
                )
            ]
        )
    }

    private func undoLastMerge(in store: DictationStore) throws {
        try store.undoMeetingPeopleMerge(id: try #require(store.meetingPeopleMergeHistory().first?.id))
    }

    private func assignment(
        for label: String,
        route: SpeakerAudioRoute = .system,
        in store: DictationStore,
        meetingID: Int64
    ) throws -> SpeakerAssignment {
        let rows = try store.speakerAssignments(meetingID: meetingID)
        return try #require(rows.first { $0.speakerLabel == label && $0.route == route })
    }

    private func voiceprint(
        for label: String,
        in store: DictationStore,
        meetingID: Int64
    ) throws -> SpeakerVoiceprint {
        let rows = try store.speakerVoiceprints(meetingID: meetingID)
        return try #require(rows.first { $0.speakerLabel == label })
    }

    /// A name and a rejection journal row are keyed the same way: by the meeting,
    /// the route and the label of the row it points at.
    private func journalKey(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String
    ) -> String {
        "\(meetingID)|\(route.rawValue)|\(label)"
    }

    /// The store keeps merge journal rows internal and offers no reader for a
    /// merge that is still undoable, so the test reads the table from the file.
    private func journalEntries(in store: DictationStore) throws -> [JournalEntry] {
        var db: OpaquePointer?
        let openStatus = sqlite3_open_v2(store.resolvedDatabaseURL.path, &db, SQLITE_OPEN_READONLY, nil)
        try #require(openStatus == SQLITE_OK)
        defer { sqlite3_close(db) }
        var statement: OpaquePointer?
        let sql = "SELECT kind, row_key FROM meeting_people_merge_speaker_rows ORDER BY kind, row_key"
        let prepareStatus = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        try #require(prepareStatus == SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        var entries: [JournalEntry] = []
        var status = sqlite3_step(statement)
        while status == SQLITE_ROW {
            entries.append(
                JournalEntry(
                    kind: columnText(statement, 0),
                    rowKey: columnText(statement, 1)
                )
            )
            status = sqlite3_step(statement)
        }
        // A read that stopped on an error would make every absence check below pass.
        try #require(status == SQLITE_DONE, "The journal read stopped before the last row")
        return entries
    }

    private func journalKeys(of kind: String, in store: DictationStore) throws -> [String] {
        try journalEntries(in: store).filter { $0.kind == kind }.map(\.rowKey)
    }

    private func columnText(_ statement: OpaquePointer?, _ column: Int32) -> String {
        sqlite3_column_text(statement, column).map { String(cString: $0) } ?? ""
    }

    @Test("Clearing a label removes the journal row of the name it drops")
    func clearingALabelRemovesTheJournalRowOfTheNameItDrops() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let target = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try applyVoiceName(source, label: "Speaker 1", in: store, meetingID: meetingID)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        let key = journalKey(meetingID: meetingID, route: .system, label: "Speaker 1")
        #expect(try journalKeys(of: "assignment", in: store).contains(key))

        try store.clearSpeakerName(meetingID: meetingID, route: .system, label: "Speaker 1")

        #expect(try journalKeys(of: "assignment", in: store).contains(key) == false)
        // A name given to the merged person after the clear is the user's later
        // word, so the undo has to leave it on the target.
        try applyVoiceName(target, label: "Speaker 1", in: store, meetingID: meetingID)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        try undoLastMerge(in: store)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
    }

    @Test("Rejecting the merged person removes the journal row of the name it drops")
    func rejectingTheMergedPersonRemovesTheJournalRow() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let target = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try applyVoiceName(source, label: "Speaker 1", in: store, meetingID: meetingID)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        let key = journalKey(meetingID: meetingID, route: .system, label: "Speaker 1")

        try store.rejectSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: target)

        #expect(try journalKeys(of: "assignment", in: store).contains(key) == false)
        try applyVoiceName(target, label: "Speaker 1", in: store, meetingID: meetingID)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        try undoLastMerge(in: store)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
    }

    @Test("Deleting an assignment removes its journal row")
    func deletingAnAssignmentRemovesItsJournalRow() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let target = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try applyVoiceName(source, label: "Speaker 1", in: store, meetingID: meetingID)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        let key = journalKey(meetingID: meetingID, route: .system, label: "Speaker 1")

        try store.deleteSpeakerAssignment(meetingID: meetingID, route: .system, label: "Speaker 1")

        #expect(try journalKeys(of: "assignment", in: store).contains(key) == false)
        try applyVoiceName(target, label: "Speaker 1", in: store, meetingID: meetingID)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        try undoLastMerge(in: store)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
    }

    @Test("Discarding a capture batch removes the journal rows of the rows it drops")
    func discardingACaptureBatchRemovesTheJournalRows() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let target = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        let batch = "batch-synthetic-1"
        try captureVoice(source, label: "Speaker 1", batchID: batch, in: store, meetingID: meetingID)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        let storedPrint = try voiceprint(for: "Speaker 1", in: store, meetingID: meetingID)
        let printID = try #require(storedPrint.id)
        let key = journalKey(meetingID: meetingID, route: .system, label: "Speaker 1")
        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(printID)"))
        #expect(try journalKeys(of: "assignment", in: store).contains(key))

        try store.deleteSpeakerRows(batchID: batch)

        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(printID)") == false)
        #expect(try journalKeys(of: "assignment", in: store).contains(key) == false)
        try applyVoiceName(target, label: "Speaker 1", in: store, meetingID: meetingID)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        try undoLastMerge(in: store)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
    }

    @Test("Deleting a meeting removes the journal rows that name it")
    func deletingAMeetingRemovesTheJournalRowsThatNameIt() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let target = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try applyVoiceName(source, label: "Speaker 1", in: store, meetingID: meetingID)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        let key = journalKey(meetingID: meetingID, route: .system, label: "Speaker 1")
        #expect(try journalKeys(of: "assignment", in: store).contains(key))

        try store.deleteMeeting(id: meetingID)

        let remaining = try journalEntries(in: store).filter { $0.rowKey.hasPrefix("\(meetingID)|") }
        #expect(remaining.isEmpty)
    }

    @Test("Deleting a meeting removes the journaled print the merge moved")
    func deletingAMeetingRemovesTheJournaledPrintTheMergeMoved() throws {
        let store = try makeStore()
        let firstMeeting = try makeMeeting(in: store, title: "first")
        let secondMeeting = try makeMeeting(in: store, title: "second")
        let source = try makePerson(in: store, meetingID: firstMeeting, name: "person-a")
        let target = try makePerson(in: store, meetingID: firstMeeting, name: "person-b")
        try captureVoice(
            source,
            label: "Speaker 1",
            batchID: "batch-first",
            in: store,
            meetingID: firstMeeting
        )
        try captureVoice(
            source,
            label: "Speaker 1",
            batchID: "batch-second",
            in: store,
            meetingID: secondMeeting
        )
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        let firstPrint = try voiceprint(for: "Speaker 1", in: store, meetingID: firstMeeting)
        let secondPrint = try voiceprint(for: "Speaker 1", in: store, meetingID: secondMeeting)
        let firstPrintID = try #require(firstPrint.id)
        let secondPrintID = try #require(secondPrint.id)
        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(firstPrintID)"))
        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(secondPrintID)"))

        try store.deleteMeeting(id: firstMeeting)

        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(firstPrintID)") == false)
        // The print of the meeting that stays keeps the journal key its undo
        // addresses by id.
        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(secondPrintID)"))
    }

    @Test("Discarding a capture batch removes only the journaled print it owns")
    func discardingACaptureBatchRemovesOnlyTheJournaledPrintItOwns() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let target = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try captureVoice(source, label: "Speaker 1", batchID: "batch-dropped", in: store, meetingID: meetingID)
        try captureVoice(source, label: "Speaker 2", batchID: "batch-kept", in: store, meetingID: meetingID)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        let droppedPrint = try voiceprint(for: "Speaker 1", in: store, meetingID: meetingID)
        let keptPrint = try voiceprint(for: "Speaker 2", in: store, meetingID: meetingID)
        let droppedPrintID = try #require(droppedPrint.id)
        let keptPrintID = try #require(keptPrint.id)
        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(droppedPrintID)"))
        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(keptPrintID)"))

        try store.deleteSpeakerRows(batchID: "batch-dropped")

        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(droppedPrintID)") == false)
        // The print of the other batch is still on the merged person, so its key stays.
        #expect(try journalKeys(of: "voiceprint", in: store).contains("\(keptPrintID)"))
        #expect(try voiceprint(for: "Speaker 2", in: store, meetingID: meetingID).personID == target)
    }

    @Test("Confirming a label on one route removes the journal key of its name elsewhere")
    func confirmingALabelOnOneRouteRemovesTheJournalKeyOfItsNameElsewhere() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let target = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try applyVoiceName(source, label: "Speaker 1", in: store, meetingID: meetingID)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        let key = journalKey(meetingID: meetingID, route: .system, label: "Speaker 1")
        #expect(try journalKeys(of: "assignment", in: store).contains(key))

        // A confirmed name owns the label on every route, so the name it drops on
        // the other route must lose the journal key that would bring it back.
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .mixed,
            label: "Speaker 1",
            personID: target
        )

        #expect(try journalKeys(of: "assignment", in: store).contains(key) == false)
        try applyVoiceName(target, label: "Speaker 1", in: store, meetingID: meetingID)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
        try undoLastMerge(in: store)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: meetingID).personID == target)
    }

    @Test("Clearing one meeting's label keeps another meeting's journal row")
    func clearingOneMeetingsLabelKeepsAnotherMeetingsJournalRow() throws {
        let store = try makeStore()
        let firstMeeting = try makeMeeting(in: store, title: "first")
        let secondMeeting = try makeMeeting(in: store, title: "second")
        let source = try makePerson(in: store, meetingID: firstMeeting, name: "person-a")
        let target = try makePerson(in: store, meetingID: firstMeeting, name: "person-b")
        try applyVoiceName(source, label: "Speaker 1", in: store, meetingID: firstMeeting)
        try applyVoiceName(
            source,
            label: "Speaker 1",
            route: .microphone,
            in: store,
            meetingID: secondMeeting
        )
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        // A prune by label alone would drop the other meeting's journal row and
        // strand its assignment on the target, so the clear reaches one key only.
        let mergedOtherMeeting = try assignment(
            for: "Speaker 1",
            route: .microphone,
            in: store,
            meetingID: secondMeeting
        )
        #expect(mergedOtherMeeting.personID == target)

        try store.clearSpeakerName(meetingID: firstMeeting, route: .system, label: "Speaker 1")
        try undoLastMerge(in: store)

        let restoredOtherMeeting = try assignment(
            for: "Speaker 1",
            route: .microphone,
            in: store,
            meetingID: secondMeeting
        )
        #expect(restoredOtherMeeting.personID == source)
        #expect(try store.speakerAssignments(meetingID: firstMeeting).isEmpty)
    }

    @Test("Clearing one meeting's names removes that meeting's journal keys only")
    func clearingOneMeetingsNamesRemovesThatMeetingsJournalKeys() throws {
        let store = try makeStore()
        let firstMeeting = try makeMeeting(in: store, title: "first")
        let secondMeeting = try makeMeeting(in: store, title: "second")
        let source = try makePerson(in: store, meetingID: firstMeeting, name: "person-a")
        let target = try makePerson(in: store, meetingID: firstMeeting, name: "person-b")
        try applyVoiceName(source, label: "Speaker 1", in: store, meetingID: firstMeeting)
        try applyVoiceName(source, label: "Speaker 1", in: store, meetingID: secondMeeting)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        let firstKey = journalKey(meetingID: firstMeeting, route: .system, label: "Speaker 1")
        let secondKey = journalKey(meetingID: secondMeeting, route: .system, label: "Speaker 1")
        #expect(try journalKeys(of: "assignment", in: store).contains(firstKey))
        #expect(try journalKeys(of: "assignment", in: store).contains(secondKey))

        try store.clearSpeakerNames(meetingID: firstMeeting)

        #expect(try journalKeys(of: "assignment", in: store).contains(firstKey) == false)
        // The names of the other meeting stay, so their journal keys stay with them.
        #expect(try journalKeys(of: "assignment", in: store).contains(secondKey))
        #expect(try store.speakerAssignments(meetingID: firstMeeting).isEmpty)
        try undoLastMerge(in: store)
        #expect(try assignment(for: "Speaker 1", in: store, meetingID: secondMeeting).personID == source)
    }

    @Test("Removing a merged rejection removes its journal key and spares a later one")
    func removingAMergedRejectionRemovesItsJournalKey() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "merged")
        let source = try makePerson(in: store, meetingID: meetingID, name: "person-a")
        let target = try makePerson(in: store, meetingID: meetingID, name: "person-b")
        try store.addSpeakerRejection(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: source
        )
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        let key = journalKey(meetingID: meetingID, route: .system, label: "Speaker 1")
        #expect(try journalKeys(of: "rejection", in: store).contains(key))
        #expect(try store.speakerRejections(meetingID: meetingID)["Speaker 1"]?.contains(target) == true)

        try store.removeSpeakerRejection(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: target
        )

        #expect(try journalKeys(of: "rejection", in: store).contains(key) == false)
        #expect(try store.speakerRejections(meetingID: meetingID)["Speaker 1"]?.contains(target) == false)
        // A rejection recorded again after the copied one was removed is the
        // user's later decision, so the undo of the merge leaves it standing.
        try store.addSpeakerRejection(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: target
        )
        try undoLastMerge(in: store)
        #expect(try store.speakerRejections(meetingID: meetingID)["Speaker 1"]?.contains(target) == true)
    }
}
