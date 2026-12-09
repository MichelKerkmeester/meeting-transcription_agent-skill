// ───────────────────────────────────────────────────────────────
// MODULE: Speaker People Failed Read Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("People page keeps true states after a failed write or read", .serialized)
struct SpeakerPeopleFailedReadTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-people-true-states-\(UUID().uuidString).db")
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

    private func voiceprint(
        meetingID: Int64,
        label: String,
        key: Int,
        embedding: [Float]
    ) -> SpeakerVoiceprint {
        SpeakerVoiceprint(
            meetingID: meetingID,
            route: .system,
            speakerLabel: label,
            speakerKey: "system:\(key)",
            embedding: embedding,
            modelKey: SpeakerVoiceprintModel.currentKey,
            speechSeconds: 12,
            sampleStart: 5,
            sampleEnd: 17
        )
    }

    /// A person learns a voice only from a confirmed print, so each seeded sample gets its own
    /// meeting and an explicit confirmation.
    @discardableResult
    private func seedVoice(
        person: String,
        identifier: String,
        in store: DictationStore,
        meetingTitle: String,
        embedding: [Float]
    ) throws -> (personID: String, meetingID: Int64) {
        let meetingID = try makeMeeting(in: store, title: meetingTitle)
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: identifier,
            name: person
        )
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, label: "Speaker 1", key: 1, embedding: embedding)
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personID
        )
        return (personID, meetingID)
    }

    /// A second connection installs a trigger or changes the schema, so the store keeps the code
    /// path it uses in production.
    private func runSQL(_ sql: String, in store: DictationStore) throws {
        var db: OpaquePointer?
        try #require(sqlite3_open_v2(
            store.resolvedDatabaseURL.path,
            &db,
            SQLITE_OPEN_READWRITE,
            nil
        ) == SQLITE_OK)
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
    }

    /// The delete fails inside the store, so the page meets a real write error.
    private func blockVoiceDeletes(in store: DictationStore) throws {
        try runSQL(
            """
            CREATE TRIGGER forced_voice_delete
            BEFORE DELETE ON meeting_speaker_voiceprints
            BEGIN SELECT RAISE(ABORT, 'forced'); END
            """,
            in: store
        )
    }

    @Test("A forget all that fails keeps the selection, the samples and the calibration")
    func failedForgetAllKeepsThePage() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            embedding: basisVector(at: 0)
        ).personID
        try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            embedding: basisVector(at: 9)
        )

        await model.reload()
        await model.select(personID: personA)
        await model.loadCalibration(margin: 0.05)
        let shown = try #require(model.samples.first)
        #expect(model.calibration != nil)

        try blockVoiceDeletes(in: store)
        await model.forgetAllVoices()

        // A write that removed nothing must leave every count and summary the page shows in place.
        #expect(model.selectedPersonID == personA)
        #expect(model.samples.map(\.id) == [shown.id])
        #expect(model.calibration != nil)
        #expect(model.people.count == 2)
        #expect(model.errorMessage?.contains("forgotten") == true)
    }

    @Test("A forget all that succeeds clears the selection, the samples and the calibration")
    func successfulForgetAllClearsThePage() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            embedding: basisVector(at: 0)
        ).personID
        try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            embedding: basisVector(at: 9)
        )

        await model.reload()
        await model.select(personID: personA)
        await model.loadCalibration(margin: 0.05)
        #expect(model.samples.count == 1)
        #expect(model.calibration != nil)

        await model.forgetAllVoices()

        #expect(model.selectedPersonID == nil)
        #expect(model.samples.isEmpty)
        #expect(model.calibration == nil)
        #expect(!model.calibrationFailed)
        #expect(model.errorMessage == nil)
        #expect(try store.peopleWithVoices().isEmpty)
    }

    @Test("A calibration read that fails is marked until a later read clears the mark")
    func calibrationFailureFollowsTheRead() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            embedding: basisVector(at: 0)
        )
        try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            embedding: basisVector(at: 9)
        )

        await model.loadCalibration(margin: 0.05)
        #expect(model.calibration != nil)
        #expect(!model.calibrationFailed)

        // The replay reads a table that is gone, so the read throws the way a broken database does.
        try runSQL(
            "ALTER TABLE meeting_speaker_voiceprints RENAME TO meeting_speaker_voiceprints_unreadable",
            in: store
        )
        await model.loadCalibration(margin: 0.05)

        #expect(model.calibrationFailed)
        #expect(model.errorMessage != nil)
        // The card under an empty calibration speaks for this read, so it reports the failure.
        #expect(PeopleViewModel.emptyCalibrationNote(failed: model.calibrationFailed)
            == "Calibration could not be computed.")

        try runSQL(
            "ALTER TABLE meeting_speaker_voiceprints_unreadable RENAME TO meeting_speaker_voiceprints",
            in: store
        )
        await model.loadCalibration(margin: 0.05)

        #expect(!model.calibrationFailed)
        #expect(model.calibration != nil)
        // A read that finished clears the failure, so the card asks for more samples instead.
        #expect(PeopleViewModel.emptyCalibrationNote(failed: model.calibrationFailed)
            == "Calibration needs confirmed voice samples from at least two meetings.")
    }

    @Test("The empty calibration note names a failed read instead of too few samples")
    func emptyCalibrationNoteNamesTheCause() {
        // A read that finished with too little to calibrate leaves the samples question open.
        #expect(PeopleViewModel.emptyCalibrationNote(failed: false)
            == "Calibration needs confirmed voice samples from at least two meetings.")
        // A replay that threw says nothing about the samples, so the note must not blame them.
        #expect(PeopleViewModel.emptyCalibrationNote(failed: true)
            == "Calibration could not be computed.")
    }

    @Test("The sample summary shows a proved count and never a zero no read proved")
    func sampleSummaryFollowsTheRead() {
        // A finished read speaks for itself, even when it found nothing.
        #expect(PersonVoiceDetailView.sampleSummary(
            loaded: true, loadedCount: 0, personCount: 3
        ) == "0 voice samples")
        #expect(PersonVoiceDetailView.sampleSummary(
            loaded: true, loadedCount: 1, personCount: 3
        ) == "1 voice sample")
        #expect(PersonVoiceDetailView.sampleSummary(
            loaded: true, loadedCount: 4, personCount: 3
        ) == "4 voice samples")

        // A read that has not finished, or that failed, falls back to the person's own count.
        #expect(PersonVoiceDetailView.sampleSummary(
            loaded: false, loadedCount: 0, personCount: 1
        ) == "1 voice sample")
        #expect(PersonVoiceDetailView.sampleSummary(
            loaded: false, loadedCount: 0, personCount: 5
        ) == "5 voice samples")
        #expect(PersonVoiceDetailView.sampleSummary(
            loaded: false, loadedCount: 0, personCount: 0
        ) == "0 voice samples")
    }

    @Test("A deleted sample leaves the page when the sample read fails")
    func deletedSampleLeavesThePageWhenTheReadFails() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            embedding: basisVector(at: 0)
        ).personID
        try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            embedding: basisVector(at: 3)
        )

        await model.reload()
        await model.select(personID: personA)
        #expect(model.samples.count == 2)
        let doomed = try #require(model.samples.first { $0.meetingTitle == "Synthetic meeting 1" })
        let kept = try #require(model.samples.first { $0.meetingTitle == "Synthetic meeting 2" })

        // The sample read names a column the table does not have, so the read after the delete
        // fails while the delete by id still removes the row.
        try runSQL("ALTER TABLE meeting_speaker_voiceprints DROP COLUMN speech_seconds", in: store)

        await model.deleteSample(id: doomed.id)

        // The page drops the row it knows was deleted, even though it could not read the list again.
        #expect(!model.samples.contains { $0.id == doomed.id })
        #expect(model.samples.contains { $0.id == kept.id })
        #expect(model.samplesFailed)
        #expect(model.selectedPersonID == personA)
        // A count that survives the dropped column shows the row itself is gone from the store.
        #expect(try store.peopleWithVoices().first?.sampleCount == 1)
    }
}
