// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Write Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliNativeApp

private enum SyntheticTriggerFailure: Error {
    case trigger
}

@Suite("Speaker backfill writes", .serialized)
struct SpeakerBackfillWriteTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)
    private let meetingDuration: TimeInterval = 80

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-backfill-write-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(
        in store: DictationStore,
        title: String = "Backfill meeting",
        transcript: String = "",
        recordingPath: String? = nil
    ) throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(meetingDuration),
            rawTranscript: transcript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recordingPath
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

    private func insertPrint(
        in store: DictationStore,
        meetingID: Int64,
        embedding: [Float]
    ) throws {
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: "Speaker 1",
                speakerKey: "mixed:a",
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 20
            )
        ])
    }

    /// A person learns a voice only from a print the user confirmed, so the teaching
    /// meeting brings its own print and its own confirmation.
    private func teach(
        identifier: String,
        name: String,
        embedding: [Float],
        in store: DictationStore
    ) throws -> String {
        let meetingID = try makeMeeting(in: store, title: "Teaching meeting")
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: identifier,
            name: name
        )
        try insertPrint(in: store, meetingID: meetingID, embedding: embedding)
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .mixed,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    /// Four labelled lines twenty seconds apart, so the saved transcript spans the
    /// whole recording.
    private func syntheticTranscript() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "HH:mm:ss"
        let labels = ["Speaker 1", "Speaker 2", "Speaker 1", "Speaker 2"]
        return labels.enumerated().map { index, label in
            let stamp = formatter.string(from: meetingStart.addingTimeInterval(Double(index) * 20))
            return "[\(stamp)] \(label): synthetic line \(index + 1)"
        }.joined(separator: "\n")
    }

    /// Two speakers alternate every twenty seconds, and each carries a distinct voice
    /// so only one of them matches the taught person.
    private func fakeDiarization() -> SpeakerBackfillDiarization {
        (
            segments: [
                (speakerID: "a", start: 0, end: 20),
                (speakerID: "b", start: 20, end: 40),
                (speakerID: "a", start: 40, end: 60),
                (speakerID: "b", start: 60, end: 80),
            ],
            prints: [
                "a": SpeakerPrint(
                    embedding: basisVector(at: 0),
                    speechSeconds: 20,
                    longestStart: 0,
                    longestEnd: 20
                ),
                "b": SpeakerPrint(
                    embedding: basisVector(at: 9),
                    speechSeconds: 20,
                    longestStart: 0,
                    longestEnd: 20
                ),
            ]
        )
    }

    private func makeService(
        store: DictationStore,
        diarize: @escaping @Sendable (URL) async throws -> SpeakerBackfillDiarization
    ) -> SpeakerBackfillService {
        SpeakerBackfillService(
            store: store,
            config: { AppConfig() },
            diarize: diarize,
            fileExists: { _ in true }
        )
    }

    private struct Fixture {
        let store: DictationStore
        let meetingID: Int64
        let service: SpeakerBackfillService
        let candidate: SpeakerBackfillCandidate
    }

    /// One kept recording with two speakers, and one person taught the first of them.
    private func makeFixture() throws -> Fixture {
        let store = try makeStore()
        let path = "/tmp/synthetic-backfill-write-recording.m4a"
        let meetingID = try makeMeeting(
            in: store,
            transcript: syntheticTranscript(),
            recordingPath: path
        )
        _ = try teach(
            identifier: "contact:person-a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let fake = fakeDiarization()
        let service = makeService(store: store, diarize: { _ in fake })
        let candidate = SpeakerBackfillCandidate(
            meetingID: meetingID,
            title: "Backfill meeting",
            recordingURL: URL(fileURLWithPath: path)
        )
        return Fixture(
            store: store,
            meetingID: meetingID,
            service: service,
            candidate: candidate
        )
    }

    /// A review a model can run: its own database, one taught voice, and one kept
    /// recording that exists on disk.
    @MainActor
    private func makeReview() throws -> (
        controller: MuesliController,
        store: DictationStore,
        meetingID: Int64
    ) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-backfill-write-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: root.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: root)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )
        _ = try teach(
            identifier: "contact:person-a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        // The review reads the kept recording off the disk, so the file has to exist.
        let recordingURL = root.appendingPathComponent("synthetic-recording.m4a")
        try Data("synthetic audio".utf8).write(to: recordingURL)
        let meetingID = try makeMeeting(
            in: store,
            transcript: syntheticTranscript(),
            recordingPath: recordingURL.path
        )
        return (controller: controller, store: store, meetingID: meetingID)
    }

    /// Every suggestion write is refused, and so is every print delete, so the cleanup of a
    /// failed run cannot hide a print that was stored on its own.
    private func installFailingAssignmentTrigger(atDatabase path: String) throws {
        try installTrigger(
            """
            CREATE TRIGGER synthetic_assignment_write_failure
            BEFORE INSERT ON meeting_speaker_assignments
            BEGIN
                SELECT RAISE(ABORT, 'synthetic write failure');
            END;
            CREATE TRIGGER synthetic_print_delete_failure
            BEFORE DELETE ON meeting_speaker_voiceprints
            BEGIN
                SELECT RAISE(ABORT, 'synthetic delete failure');
            END
            """,
            atDatabase: path
        )
    }

    /// The prints of a batch are deleted after the rejections named with them, so a
    /// refusal here only leaves the rejection in place when the delete is transactional.
    private func installFailingPrintDeleteTrigger(atDatabase path: String, batchID: String) throws {
        try installTrigger(
            """
            CREATE TRIGGER synthetic_batch_print_delete_failure
            BEFORE DELETE ON meeting_speaker_voiceprints
            WHEN OLD.batch_id = '\(batchID)'
            BEGIN
                SELECT RAISE(ABORT, 'synthetic delete failure');
            END
            """,
            atDatabase: path
        )
    }

    /// A rejection of a review carries no batch id, so the review names the rows it
    /// recorded. Refusing the second of two rejections shows whether the one already
    /// deleted comes back with the batch.
    private func installFailingRejectionDeleteTrigger(
        atDatabase path: String,
        label: String
    ) throws {
        try installTrigger(
            """
            CREATE TRIGGER synthetic_rejection_delete_failure
            BEFORE DELETE ON meeting_speaker_rejections
            WHEN OLD.speaker_label = '\(label)'
            BEGIN
                SELECT RAISE(ABORT, 'synthetic delete failure');
            END
            """,
            atDatabase: path
        )
    }

    private func installTrigger(_ sql: String, atDatabase path: String) throws {
        var db: OpaquePointer?
        guard sqlite3_open(path, &db) == SQLITE_OK else {
            sqlite3_close(db)
            throw SyntheticTriggerFailure.trigger
        }
        defer { sqlite3_close(db) }
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw SyntheticTriggerFailure.trigger
        }
    }

    private func removeTrigger(_ name: String, atDatabase path: String) throws {
        try installTrigger("DROP TRIGGER \(name)", atDatabase: path)
    }

    /// The run is detached, so a busy host can take seconds to deliver its report.
    @MainActor
    private func waitUntilFinished(_ model: SpeakerBackfillReviewModel) async throws {
        let deadline = Date().addingTimeInterval(30)
        while model.report == nil, Date() < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(
            model.report != nil,
            "The review filed no report: \(model.errorMessage ?? "no message")"
        )
    }

    @MainActor
    private func waitUntilIdle(_ model: SpeakerBackfillReviewModel) async throws {
        let deadline = Date().addingTimeInterval(30)
        while model.isWorking, Date() < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        try #require(
            !model.isWorking,
            "The undo of the review was still running after thirty seconds"
        )
    }

    @MainActor
    private func isRunning(_ model: SpeakerBackfillReviewModel) -> Bool {
        if case .running = model.phase { return true }
        return false
    }

    // A line saved with a carriage return ending keeps that character, which must not
    // hide the time stamp at its start.
    @Test("backfill reads every line of a transcript with carriage returns")
    func labelLinesReadsCarriageReturns() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        let transcript = [
            "[09:00:00] Speaker 1: synthetic first line",
            "[09:00:20] Speaker 2: synthetic second line",
        ].joined(separator: "\r\n")

        let lines = SpeakerBackfillService.labelLines(
            transcript: transcript,
            timelineStart: meetingStart,
            timeZone: utc
        )

        #expect(lines.count == 2, "A transcript with carriage returns was read as one line")
        #expect(lines.map { $0.label } == ["Speaker 1", "Speaker 2"])
    }

    @Test("A failed suggestion write leaves the meeting without prints")
    func failedSuggestionWriteLeavesNoPrints() async throws {
        let fixture = try makeFixture()
        try installFailingAssignmentTrigger(atDatabase: fixture.store.resolvedDatabaseURL.path)

        let candidate = fixture.candidate
        let service = fixture.service
        await #expect(throws: (any Error).self) {
            _ = try await service.run([candidate], batchID: "batch-write-failure")
        }

        let prints = try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID)
        #expect(prints.isEmpty, "The failed run kept the prints it stored before the write failed")
        let assignments = try fixture.store.speakerAssignments(meetingID: fixture.meetingID)
        #expect(assignments.isEmpty, "The failed run kept a name it could not write")

        let offered = try service.candidates().map(\.meetingID)
        #expect(
            offered.contains(fixture.meetingID),
            "A meeting the review could not name is still worth another pass"
        )
    }

    @Test("Undo removes the rejections the review recorded")
    @MainActor
    func undoRemovesReviewRejections() async throws {
        let review = try makeReview()
        let fake = fakeDiarization()
        let model = SpeakerBackfillReviewModel(controller: review.controller, diarize: { _ in fake })

        await model.loadCandidates()
        try #require(model.canStart)
        model.start()
        try await waitUntilFinished(model)

        let suggestion = try #require(model.report?.suggestions.first { $0.label == "Speaker 1" })
        await model.reject(suggestion)
        #expect(model.decisions[suggestion.id] == false)

        // A rejection on another label was made outside this pass, so the undo has to leave it.
        try review.store.addSpeakerRejection(
            meetingID: review.meetingID,
            route: .mixed,
            label: "Speaker 2",
            personID: suggestion.personID
        )

        // Undo can only remove a rejection the review wrote, so the store is read first.
        let recorded = try review.store.speakerRejections(meetingID: review.meetingID)
        try #require(
            recorded["Speaker 1"]?.contains(suggestion.personID) == true
                && recorded["Speaker 2"]?.contains(suggestion.personID) == true,
            "The store did not hold both the recorded rejection and the one it must keep"
        )

        await model.undo()

        let remaining = try review.store.speakerRejections(meetingID: review.meetingID)
        #expect(
            remaining["Speaker 1"]?.contains(suggestion.personID) != true,
            "Undo left the rejection the review recorded"
        )
        #expect(
            remaining["Speaker 2"]?.contains(suggestion.personID) == true,
            "Undo removed a rejection this pass did not record"
        )
    }

    // The rejection and the prints of the batch are removed together, so a store that
    // refuses the print delete has to put back the rejection it removed first.
    @Test("A failed rejection removal keeps the whole review")
    @MainActor
    func failedRejectionRemovalKeepsTheReview() async throws {
        let review = try makeReview()
        let fake = fakeDiarization()
        let model = SpeakerBackfillReviewModel(controller: review.controller, diarize: { _ in fake })

        await model.loadCandidates()
        try #require(model.canStart)
        model.start()
        try await waitUntilFinished(model)

        let suggestion = try #require(model.report?.suggestions.first { $0.label == "Speaker 1" })
        await model.reject(suggestion)
        let recorded = try review.store.speakerRejections(meetingID: review.meetingID)
        try #require(
            recorded["Speaker 1"]?.contains(suggestion.personID) == true,
            "The review recorded no rejection to keep"
        )

        let batchID = try #require(model.report?.batchID)
        let stored = try review.store.speakerVoiceprints(meetingID: review.meetingID)
        try #require(
            stored.contains { $0.batchID == batchID },
            "The run stored no print of its batch"
        )

        try installFailingPrintDeleteTrigger(
            atDatabase: review.store.resolvedDatabaseURL.path,
            batchID: batchID
        )
        await model.undo()

        let prints = try review.store.speakerVoiceprints(meetingID: review.meetingID)
        #expect(
            prints.contains { $0.batchID == batchID },
            "A failed undo removed the prints of its batch"
        )
        // The failed undo returns before it clears the report, so the operator keeps the
        // review to try again.
        #expect(
            model.report?.batchID == batchID,
            "A failed undo dropped the review the operator could try again"
        )
        let rejections = try review.store.speakerRejections(meetingID: review.meetingID)
        #expect(
            rejections["Speaker 1"]?.contains(suggestion.personID) == true,
            "A failed undo removed the rejection the review recorded"
        )
        #expect(
            model.errorMessage != nil,
            "The review reported no failure for an undo it could not finish"
        )
    }

    // The rejection of a review carries no batch id, so the review names the rows it
    // recorded and the store deletes them with the batch. The rejection goes first, so a
    // refusal has to put back the one already deleted and leave the batch alone.
    @Test("A refused rejection delete keeps the prints of the review")
    func refusedRejectionDeleteKeepsTheReview() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "Reviewed meeting")
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-a",
            name: "Person A"
        )
        let batchID = "batch-rejection-refusal"
        try store.insertSpeakerCapture(
            prints: [
                SpeakerVoiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    speakerLabel: "Speaker 1",
                    speakerKey: "mixed:a",
                    embedding: basisVector(at: 0),
                    modelKey: SpeakerVoiceprintModel.currentKey,
                    speechSeconds: 20,
                    batchID: batchID
                )
            ],
            assignments: [
                SpeakerAssignment(
                    meetingID: meetingID,
                    route: .mixed,
                    speakerLabel: "Speaker 1",
                    personID: personID,
                    source: .voice,
                    state: .applied,
                    batchID: batchID
                )
            ]
        )
        for label in ["Speaker 1", "Speaker 2"] {
            try store.addSpeakerRejection(
                meetingID: meetingID,
                route: .mixed,
                label: label,
                personID: personID
            )
        }
        try installFailingRejectionDeleteTrigger(
            atDatabase: store.resolvedDatabaseURL.path,
            label: "Speaker 2"
        )

        let removed: [(meetingID: Int64, rejection: SpeakerRejection)] = [
            (
                meetingID: meetingID,
                rejection: SpeakerRejection(route: .mixed, speakerLabel: "Speaker 1", personID: personID)
            ),
            (
                meetingID: meetingID,
                rejection: SpeakerRejection(route: .mixed, speakerLabel: "Speaker 2", personID: personID)
            ),
        ]
        #expect(throws: (any Error).self) {
            try store.deleteSpeakerRows(batchID: batchID, removing: removed)
        }

        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(
            prints.contains { $0.batchID == batchID },
            "A refused rejection delete removed the prints of its batch"
        )
        let names = try store.speakerAssignments(meetingID: meetingID)
        #expect(
            names.contains { $0.batchID == batchID && $0.state == .applied && $0.personID == personID },
            "A refused rejection delete removed the names of its batch"
        )
        let rejections = try store.speakerRejections(meetingID: meetingID)
        #expect(
            rejections["Speaker 1"]?.contains(personID) == true,
            "A refused rejection delete removed a rejection it had already deleted"
        )
        #expect(
            rejections["Speaker 2"]?.contains(personID) == true,
            "A refused rejection delete removed the rejection it refused"
        )

        // Without the trigger the same delete goes through, so the rows above were kept
        // by the refusal and not by a store that deletes nothing.
        try removeTrigger(
            "synthetic_rejection_delete_failure",
            atDatabase: store.resolvedDatabaseURL.path
        )
        try store.deleteSpeakerRows(batchID: batchID, removing: removed)
        #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        #expect(try store.speakerRejections(meetingID: meetingID).isEmpty)
    }

    @Test("Start shows the running state before it yields")
    @MainActor
    func startShowsRunningStateAtOnce() async throws {
        let review = try makeReview()
        let fake = fakeDiarization()
        let model = SpeakerBackfillReviewModel(
            controller: review.controller,
            diarize: { _ in
                try await Task.sleep(for: .seconds(2))
                return fake
            }
        )

        await model.loadCandidates()
        try #require(model.canStart)

        model.start()
        // Read without a suspension, so a progress update cannot have set the state.
        #expect(isRunning(model), "Start left the review idle until a progress update arrived")

        model.cancel()
        try await waitUntilIdle(model)
    }
}
