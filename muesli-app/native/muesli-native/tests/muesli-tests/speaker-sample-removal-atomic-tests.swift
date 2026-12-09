// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Sample Removal Atomic Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliNativeApp

/// Removing a sample also renames the labels it backed, so a rename that fails
/// must leave the sample and every name exactly as they were.
@Suite("Speaker sample removal is one transaction", .serialized)
struct SpeakerSampleRemovalAtomicTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-sample-removal-atomic-\(UUID().uuidString).db")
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

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    /// A unit vector whose cosine with the first basis axis is the requested score.
    private func blend(similarity: Float) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[0] = similarity
        values[1] = (1 - similarity * similarity).squareRoot()
        return values
    }

    /// The print a capture pass stores for one label, so the matcher has a candidate to judge.
    private func insertPrint(
        in store: DictationStore,
        meetingID: Int64,
        embedding: [Float]
    ) throws {
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
    }

    /// A person learns a voice only from a confirmed print, so teaching uses its
    /// own meeting and an explicit confirmation.
    private func teach(
        identifier: String,
        name: String,
        embedding: [Float],
        in store: DictationStore
    ) throws -> String {
        let meetingID = try makeMeeting(in: store, title: "Teaching")
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: identifier,
            name: name
        )
        try insertPrint(in: store, meetingID: meetingID, embedding: embedding)
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    /// The trigger lives on a second connection, so the store keeps the code path
    /// it uses in production.
    private func addTrigger(_ sql: String, to store: DictationStore) throws {
        var db: OpaquePointer?
        try #require(
            sqlite3_open_v2(store.resolvedDatabaseURL.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK
        )
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
    }

    private func dropTrigger(_ name: String, from store: DictationStore) throws {
        var db: OpaquePointer?
        try #require(
            sqlite3_open_v2(store.resolvedDatabaseURL.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK
        )
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, "DROP TRIGGER \(name)", nil, nil, nil) == SQLITE_OK)
    }

    @Test("a failed rename keeps the deleted sample")
    func failedRenameKeepsTheDeletedSample() throws {
        let store = try makeStore()
        let config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try service.rerunMatcher(meetingID: meetingID)
        let named = try store.speakerDisplayNames(meetingID: meetingID)
        try #require(named["Speaker 1"] == "Person A")
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let automatic = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        try #require(automatic.personID == personA)
        try #require(automatic.source == .voice)
        try #require(!automatic.locked)
        try #require(automatic.state == .applied)
        let taughtSamples = try store.voiceSamples(personID: personA)
        let sampleID = try #require(taughtSamples.first?.id)
        try #require(taughtSamples.count == 1)

        try addTrigger(
            """
            CREATE TRIGGER forced_assignment_delete
            BEFORE DELETE ON meeting_speaker_assignments
            BEGIN SELECT RAISE(ABORT, 'forced'); END
            """,
            to: store
        )
        #expect(throws: (any Error).self) {
            try service.removeVoiceSample(id: sampleID, personID: personA)
        }
        try dropTrigger("forced_assignment_delete", from: store)

        let keptSamples = try store.voiceSamples(personID: personA)
        #expect(keptSamples.count == 1)
        #expect(keptSamples.first?.id == sampleID)
        let keptNames = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(keptNames["Speaker 1"] == "Person A")
        let keptRows = try store.speakerAssignments(meetingID: meetingID)
        let kept = try #require(keptRows.first { $0.speakerLabel == "Speaker 1" })
        #expect(kept.personID == personA)
        #expect(kept.source == .voice)
        #expect(!kept.locked)
        #expect(kept.state == .applied)

        // With nothing left to fail, the same removal must go through, so the
        // trigger is what kept the sample and the name.
        try service.removeVoiceSample(id: sampleID, personID: personA)
        #expect(try store.voiceSamples(personID: personA).isEmpty)
        let clearedNames = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(clearedNames["Speaker 1"] == nil)
    }

    @Test("a failed rematch keeps the forgotten voice")
    func failedRematchKeepsTheForgottenVoice() throws {
        let store = try makeStore()
        let config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let personB = try teach(
            identifier: "contact:b",
            name: "Person B",
            embedding: blend(similarity: 0.8),
            in: store
        )
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try service.rerunMatcher(meetingID: meetingID)
        let named = try store.speakerDisplayNames(meetingID: meetingID)
        try #require(named["Speaker 1"] == "Person A")
        let taughtSamples = try store.voiceSamples(personID: personA)
        let sampleID = try #require(taughtSamples.first?.id)
        try #require(taughtSamples.count == 1)

        try addTrigger(
            """
            CREATE TRIGGER forced_assignment_insert
            BEFORE INSERT ON meeting_speaker_assignments
            BEGIN SELECT RAISE(ABORT, 'forced'); END
            """,
            to: store
        )
        #expect(throws: (any Error).self) {
            try service.forgetVoices(personID: personA)
        }
        try dropTrigger("forced_assignment_insert", from: store)

        let keptSamples = try store.voiceSamples(personID: personA)
        #expect(keptSamples.count == 1)
        #expect(keptSamples.first?.id == sampleID)
        let keptNames = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(keptNames["Speaker 1"] == "Person A")
        let keptRows = try store.speakerAssignments(meetingID: meetingID)
        let kept = try #require(keptRows.first { $0.speakerLabel == "Speaker 1" })
        #expect(kept.personID == personA)
        #expect(kept.source == .voice)
        #expect(!kept.locked)

        // With nothing left to fail, the same removal must now hand the label to
        // the next voice the matcher accepts.
        try service.forgetVoices(personID: personA)
        #expect(try store.voiceSamples(personID: personA).isEmpty)

        let thresholds = SpeakerIdentityCapture.thresholds(from: config)
        let people = try store.personVoiceSamples(minimumSeconds: thresholds.minimumTeachSeconds)
        let meetingPrints = try store.speakerVoiceprints(meetingID: meetingID)
        let candidatePrint = try #require(meetingPrints.first { $0.speakerLabel == "Speaker 1" })
        let outcomes = SpeakerVoiceprintMatcher.match(
            candidates: [
                SpeakerVoiceprintMatcher.Candidate(
                    label: candidatePrint.speakerLabel,
                    route: candidatePrint.route,
                    embedding: candidatePrint.embedding,
                    modelKey: candidatePrint.modelKey,
                    speechSeconds: candidatePrint.speechSeconds
                )
            ],
            people: people,
            rejectedPersonIDsByLabel: [:],
            lockedLabels: [],
            thresholds: thresholds,
            autoNamingEnabled: config.speakerAutoNamingEnabled
        )
        let outcome = try #require(outcomes["Speaker 1"])
        switch outcome {
        case .auto(let personID, let score):
            #expect(personID == personB)
            #expect(score >= thresholds.autoSimilarity)
            let names = try store.speakerDisplayNames(meetingID: meetingID)
            #expect(names["Speaker 1"] == "Person B")
        case .suggest(let personID, let score):
            #expect(personID == personB)
            #expect(score >= thresholds.suggestSimilarity)
            let names = try store.speakerDisplayNames(meetingID: meetingID)
            #expect(names["Speaker 1"] == nil)
        case .none:
            Issue.record("Person B should be the next match for this label")
        }
        let matchedRows = try store.speakerAssignments(meetingID: meetingID)
        let matched = try #require(matchedRows.first { $0.speakerLabel == "Speaker 1" })
        #expect(matched.personID == personB)
        #expect(matched.source == .voice)
        #expect(!matched.locked)
    }
}
