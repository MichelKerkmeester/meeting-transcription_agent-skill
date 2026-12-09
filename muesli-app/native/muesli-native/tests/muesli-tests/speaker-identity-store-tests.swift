// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Identity Store Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
@testable import MuesliCore

@Suite("Speaker identity store")
struct SpeakerIdentityStoreTests {
    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-identity-\(UUID().uuidString).db")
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

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    private func voiceprint(
        meetingID: Int64,
        label: String,
        embedding: [Float],
        personID: String? = nil,
        confirmed: Bool = false,
        speechSeconds: Double = 12,
        batchID: String? = nil
    ) -> SpeakerVoiceprint {
        SpeakerVoiceprint(
            meetingID: meetingID,
            route: .system,
            speakerLabel: label,
            speakerKey: "system:\(label)",
            personID: personID,
            confirmed: confirmed,
            embedding: embedding,
            modelKey: SpeakerVoiceprintModel.currentKey,
            speechSeconds: speechSeconds,
            batchID: batchID
        )
    }

    @Test("Voice prints read back with their label, vector and speech seconds")
    func voiceprintRoundTrip() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let firstVector = basisVector(at: 0)
        let secondVector = basisVector(at: 7)
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: firstVector, speechSeconds: 21),
            voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: secondVector, speechSeconds: 9.5),
        ])

        let saved = try store.speakerVoiceprints(meetingID: meetingID)

        #expect(saved.count == 2)
        #expect(saved.map(\.speakerLabel) == ["Speaker 1", "Speaker 2"])
        #expect(saved.map(\.embedding) == [firstVector, secondVector])
        #expect(saved.map(\.speechSeconds) == [21, 9.5])
        #expect(saved.allSatisfy { $0.modelKey == SpeakerVoiceprintModel.currentKey })
        #expect(saved.allSatisfy { $0.route == .system })
        #expect(saved.allSatisfy { $0.meetingID == meetingID })
        #expect(saved.allSatisfy { $0.dimension == SpeakerVoiceprintModel.dimension })
    }

    @Test("Confirming a label teaches the person once its sample is long enough")
    func confirmSpeakerTeachesPerson() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personID = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: basisVector(at: 0)),
            voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: basisVector(at: 3)),
        ])

        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        let confirmed = try #require(saved.first { $0.speakerLabel == "Speaker 1" })
        #expect(confirmed.confirmed)
        #expect(confirmed.personID == personID)
        #expect(saved.first { $0.speakerLabel == "Speaker 2" }?.confirmed == false)
        #expect(saved.first { $0.speakerLabel == "Speaker 2" }?.personID == nil)

        let taught = try store.personVoiceSamples(minimumSeconds: 10)
        #expect(taught.map(\.personID) == [personID])
        #expect(taught.first?.samples.count == 1)
        #expect(taught.first?.samples.first?.modelKey == SpeakerVoiceprintModel.currentKey)
        #expect(try store.personVoiceSamples(minimumSeconds: 13).isEmpty)
        #expect(try store.voiceSamples(personID: personID).map(\.speakerLabel) == ["Speaker 1"])
    }

    @Test("Only applied assignments rename a label")
    func displayNamesUseAppliedAssignments() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        let personB = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b", name: "Person B")
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .system,
            speakerLabel: "Speaker 1",
            personID: personA,
            source: .user,
            state: .applied,
            locked: true
        ))
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .system,
            speakerLabel: "Speaker 2",
            personID: personB,
            score: 0.71,
            source: .voice,
            state: .suggested
        ))

        let names = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(names == ["Speaker 1": "Person A"])
        #expect(names["Speaker 2"] == nil)

        try store.deleteSpeakerAssignment(meetingID: meetingID, route: .system, label: "Speaker 1")
        #expect(try store.speakerDisplayNames(meetingID: meetingID).isEmpty)
        #expect(try store.speakerAssignments(meetingID: meetingID).map(\.speakerLabel) == ["Speaker 2"])

        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .system,
            speakerLabel: "Speaker 1",
            personID: personA,
            source: .user,
            state: .applied,
            locked: true
        ))
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 1"] == "Person A")

        try store.forgetVoices(personID: personA)
        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 1": "Person A"])
        #expect(try store.speakerAssignments(meetingID: meetingID).map(\.speakerLabel).sorted() == ["Speaker 1", "Speaker 2"])
    }

    @Test("Confirming a label on one route replaces its name on another route")
    func confirmReplacesNameOnOtherRoute() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        let personB = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b", name: "Person B")
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .system,
            speakerLabel: "Speaker 1",
            personID: personA,
            source: .user,
            state: .applied,
            locked: true
        ))

        try store.confirmSpeaker(meetingID: meetingID, route: .mixed, label: "Speaker 1", personID: personB)

        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 1": "Person B"])
        let rows = try store.speakerAssignments(meetingID: meetingID)
        #expect(rows.count == 1)
        #expect(rows.first?.route == .mixed)
    }

    @Test("Rejections are stored per label and person")
    func rejectionsAreStoredPerLabel() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let otherMeetingID = try makeMeeting(in: store, title: "Other")

        try store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 1", personID: "person-a")
        #expect(try store.speakerRejections(meetingID: meetingID) == ["Speaker 1": ["person-a"]])

        try store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 1", personID: "person-a")
        try store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 1", personID: "person-b")
        #expect(try store.speakerRejections(meetingID: meetingID) == ["Speaker 1": ["person-a", "person-b"]])

        try store.addSpeakerRejection(meetingID: meetingID, route: .microphone, label: "Speaker 1", personID: "person-c")
        #expect(try store.speakerRejections(meetingID: meetingID)["Speaker 1"] == Set(["person-a", "person-b", "person-c"]))
        #expect(try store.speakerRejections(meetingID: otherMeetingID).isEmpty)
    }

    @Test("Deleting one sample leaves the rest and forgetting all voices clears every print")
    func deleteOneSampleThenForgetAll() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: basisVector(at: 0)),
            voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: basisVector(at: 1)),
        ])
        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(saved.count == 2)
        let removable = try #require(saved.first { $0.speakerLabel == "Speaker 1" })

        try store.deleteVoiceSample(id: try #require(removable.id))

        let remaining = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(remaining.map(\.speakerLabel) == ["Speaker 2"])
        #expect(try store.unnamedVoiceprints().map(\.speakerLabel) == ["Speaker 2"])

        try store.forgetAllVoices()

        #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)
        #expect(try store.unnamedVoiceprints().isEmpty)
    }

    @Test("Deleting a meeting drops its speaker rows and clearing meetings drops all of them")
    func meetingLifecycleClearsSpeakerRows() throws {
        let store = try makeStore()
        let deletedID = try makeMeeting(in: store, title: "Deleted")
        let keptID = try makeMeeting(in: store, title: "Kept")
        for meetingID in [deletedID, keptID] {
            try store.insertSpeakerVoiceprints([
                voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: basisVector(at: 0)),
            ])
            try store.upsertSpeakerAssignment(SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: "person-a",
                source: .voice,
                state: .suggested
            ))
            try store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 1", personID: "person-b")
        }

        try store.deleteMeeting(id: deletedID)

        #expect(try store.speakerVoiceprints(meetingID: deletedID).isEmpty)
        #expect(try store.speakerAssignments(meetingID: deletedID).isEmpty)
        #expect(try store.speakerRejections(meetingID: deletedID).isEmpty)
        #expect(try store.speakerVoiceprints(meetingID: keptID).count == 1)
        #expect(try store.speakerAssignments(meetingID: keptID).count == 1)
        #expect(try store.speakerRejections(meetingID: keptID).count == 1)

        try store.clearMeetings()

        #expect(try store.speakerVoiceprints(meetingID: keptID).isEmpty)
        #expect(try store.speakerAssignments(meetingID: keptID).isEmpty)
        #expect(try store.speakerRejections(meetingID: keptID).isEmpty)
        #expect(try store.unnamedVoiceprints().isEmpty)
    }

    @Test("Merging people moves speaker rows to the target and undo returns them")
    func mergeMovesSpeakerRows() throws {
        let store = try makeStore()
        let firstID = try makeMeeting(in: store, title: "First")
        let secondID = try makeMeeting(in: store, title: "Second")
        let target = try makePerson(
            in: store,
            meetingID: firstID,
            identifier: "contact:a",
            name: "Person A",
            email: "shared-contact-key"
        )
        let source = try makePerson(
            in: store,
            meetingID: secondID,
            identifier: "contact:b",
            name: "Person B",
            email: "shared-contact-key"
        )
        #expect(try store.duplicateMeetingPeople().count == 1)
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: firstID, label: "Speaker 1", embedding: basisVector(at: 0), personID: source, confirmed: true),
        ])
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: secondID,
            route: .system,
            speakerLabel: "Speaker 1",
            personID: source,
            source: .user,
            state: .applied,
            locked: true
        ))

        try store.mergeMeetingPeople(targetID: target, sourceID: source)

        #expect(try store.speakerVoiceprints(meetingID: firstID).first?.personID == target)
        #expect(try store.speakerAssignments(meetingID: secondID).first?.personID == target)
        #expect(try store.peopleWithVoices().map { $0.personID } == [target])

        try store.undoMeetingPeopleMerge(id: try #require(store.meetingPeopleMergeHistory().first?.id))

        #expect(try store.speakerVoiceprints(meetingID: firstID).first?.personID == source)
        #expect(try store.speakerAssignments(meetingID: secondID).first?.personID == source)
        #expect(try store.peopleWithVoices().map { $0.personID } == [source])

        try store.mergeMeetingPeople(targetID: target, sourceID: source)

        #expect(try store.speakerVoiceprints(meetingID: firstID).first?.personID == target)
        #expect(try store.speakerAssignments(meetingID: secondID).first?.personID == target)
        #expect(try store.speakerVoiceprints(meetingID: firstID).first?.confirmed == true)
    }

    @Test("Writing a print again keeps its row id, so a merge undo still returns it")
    func rewrittenPrintKeepsIDThroughMergeUndo() throws {
        let store = try makeStore()
        let firstID = try makeMeeting(in: store, title: "First")
        let secondID = try makeMeeting(in: store, title: "Second")
        let target = try makePerson(
            in: store,
            meetingID: firstID,
            identifier: "contact:a",
            name: "Person A",
            email: "shared-contact-key"
        )
        let source = try makePerson(
            in: store,
            meetingID: secondID,
            identifier: "contact:b",
            name: "Person B",
            email: "shared-contact-key"
        )
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: firstID, label: "Speaker 1", embedding: basisVector(at: 0), personID: source, confirmed: true),
        ])
        let originalID = try #require(store.speakerVoiceprints(meetingID: firstID).first?.id)

        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: firstID, label: "Speaker 1", embedding: basisVector(at: 2), personID: target, confirmed: true),
        ])

        let rewritten = try #require(store.speakerVoiceprints(meetingID: firstID).first)
        #expect(rewritten.id == originalID)
        #expect(rewritten.embedding == basisVector(at: 2))

        try store.undoMeetingPeopleMerge(id: try #require(store.meetingPeopleMergeHistory().first?.id))

        #expect(try store.speakerVoiceprints(meetingID: firstID).first?.personID == source)
        #expect(try store.speakerVoiceprints(meetingID: firstID).count == 1)
    }

    @Test("A merge undo removes copied rejections and keeps the ones the target held")
    func mergeUndoKeepsTargetRejections() throws {
        let store = try makeStore()
        let firstID = try makeMeeting(in: store, title: "First")
        let secondID = try makeMeeting(in: store, title: "Second")
        let target = try makePerson(
            in: store,
            meetingID: firstID,
            identifier: "contact:a",
            name: "Person A",
            email: "shared-contact-key"
        )
        let source = try makePerson(
            in: store,
            meetingID: secondID,
            identifier: "contact:b",
            name: "Person B",
            email: "shared-contact-key"
        )
        // The merge journals only the rejections it copies, so the undo takes those
        // back and keeps both the target's own label and the one both people reject.
        try store.addSpeakerRejection(meetingID: firstID, route: .system, label: "Speaker 1", personID: source)
        try store.addSpeakerRejection(meetingID: firstID, route: .system, label: "Speaker 2", personID: source)
        try store.addSpeakerRejection(meetingID: firstID, route: .system, label: "Speaker 3", personID: target)
        try store.addSpeakerRejection(meetingID: firstID, route: .system, label: "Speaker 4", personID: source)
        try store.addSpeakerRejection(meetingID: firstID, route: .system, label: "Speaker 4", personID: target)

        try store.mergeMeetingPeople(targetID: target, sourceID: source)

        let merged = try store.speakerRejections(meetingID: firstID)
        #expect(merged["Speaker 1"] == Set([target, source]))
        #expect(merged["Speaker 2"] == Set([target, source]))
        #expect(merged["Speaker 3"] == Set([target]))
        #expect(merged["Speaker 4"] == Set([target, source]))

        try store.undoMeetingPeopleMerge(id: try #require(store.meetingPeopleMergeHistory().first?.id))

        let restored = try store.speakerRejections(meetingID: firstID)
        #expect(restored["Speaker 1"] == Set([source]))
        #expect(restored["Speaker 2"] == Set([source]))
        #expect(restored["Speaker 3"] == Set([target]))
        #expect(restored["Speaker 4"] == Set([source, target]))
    }

    @Test("Opening the store again keeps one copy of each speaker table")
    func migrationRunsTwice() throws {
        let store = try makeStore()
        try store.migrateIfNeeded()
        let reopened = DictationStore(databaseURL: store.resolvedDatabaseURL)
        try reopened.migrateIfNeeded()

        var db: OpaquePointer?
        #expect(sqlite3_open_v2(store.resolvedDatabaseURL.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK)
        defer { sqlite3_close(db) }
        var statement: OpaquePointer?
        let sql = """
            SELECT COUNT(*) FROM sqlite_master WHERE type = 'table' AND name IN (
              'meeting_speaker_voiceprints', 'meeting_speaker_assignments',
              'meeting_speaker_rejections', 'meeting_people_merge_speaker_rows',
              'meeting_speaker_dropped_names', 'meeting_people_merge_dropped_names')
            """
        #expect(sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK)
        defer { sqlite3_finalize(statement) }
        #expect(sqlite3_step(statement) == SQLITE_ROW)
        #expect(sqlite3_column_int(statement, 0) == 6)
    }

    @Test("Discarding a capture batch removes only that batch's rows")
    func deleteSpeakerRowsForBatch() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: basisVector(at: 0), batchID: "batch-a"),
            voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: basisVector(at: 1), batchID: "batch-b"),
        ])
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .system,
            speakerLabel: "Speaker 1",
            personID: "person-a",
            source: .voice,
            state: .suggested,
            batchID: "batch-a"
        ))
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .system,
            speakerLabel: "Speaker 2",
            personID: "person-b",
            source: .voice,
            state: .suggested,
            batchID: "batch-b"
        ))

        try store.deleteSpeakerRows(batchID: "batch-a")

        #expect(try store.speakerVoiceprints(meetingID: meetingID).map(\.speakerLabel) == ["Speaker 2"])
        #expect(try store.speakerVoiceprints(meetingID: meetingID).compactMap(\.batchID) == ["batch-b"])
        #expect(try store.speakerAssignments(meetingID: meetingID).map(\.speakerLabel) == ["Speaker 2"])
        #expect(try store.speakerAssignments(meetingID: meetingID).compactMap(\.batchID) == ["batch-b"])
    }
}
