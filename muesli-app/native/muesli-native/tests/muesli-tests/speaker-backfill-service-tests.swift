// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Service Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliNativeApp

@Suite("Speaker backfill service", .serialized)
struct SpeakerBackfillServiceTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)
    private let meetingDuration: TimeInterval = 80

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-backfill-\(UUID().uuidString).db")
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

    /// The print a capture pass stores for one raw speaker, so a meeting has a
    /// voice of its own.
    private func insertPrint(
        in store: DictationStore,
        meetingID: Int64,
        label: String = "Speaker 1",
        key: String = "a",
        embedding: [Float]
    ) throws {
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: label,
                speakerKey: "mixed:\(key)",
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 20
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
            route: .mixed,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    /// Four labelled lines twenty seconds apart, so the saved transcript spans
    /// the whole recording.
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

    /// Two speakers alternate every twenty seconds, and each carries a distinct
    /// voice so only one of them matches the taught person.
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

    private func syntheticRecordingPath(_ index: Int) -> String {
        "/tmp/synthetic-recording-\(index).m4a"
    }

    private func makeService(
        store: DictationStore,
        config: AppConfig = AppConfig(),
        diarize: @escaping @Sendable (URL) async throws -> SpeakerBackfillDiarization,
        fileExists: @escaping (URL) -> Bool = { _ in true }
    ) -> SpeakerBackfillService {
        SpeakerBackfillService(
            store: store,
            config: { config },
            diarize: diarize,
            fileExists: fileExists
        )
    }

    /// One kept recording with two speakers, and Person A taught the first voice.
    private struct BackfillFixture {
        let store: DictationStore
        let meetingID: Int64
        let personA: String
        let service: SpeakerBackfillService
        let candidate: SpeakerBackfillCandidate
    }

    private func makeBackfillFixture() throws -> BackfillFixture {
        let store = try makeStore()
        let path = syntheticRecordingPath(1)
        let meetingID = try makeMeeting(
            in: store,
            title: "Backfill meeting",
            transcript: syntheticTranscript(),
            recordingPath: path
        )
        let personA = try teach(
            identifier: "contact:a",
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
        return BackfillFixture(
            store: store,
            meetingID: meetingID,
            personA: personA,
            service: service,
            candidate: candidate
        )
    }

    @Test("candidates list a kept recording without prints")
    func candidatesListKeptRecordingWithoutPrints() throws {
        let store = try makeStore()
        let transcript = syntheticTranscript()
        let keptPath = syntheticRecordingPath(1)
        let keptMeetingID = try makeMeeting(
            in: store,
            title: "Kept recording",
            transcript: transcript,
            recordingPath: keptPath
        )
        _ = try makeMeeting(in: store, title: "No recording", transcript: transcript)
        let printedMeetingID = try makeMeeting(
            in: store,
            title: "Already printed",
            transcript: transcript,
            recordingPath: syntheticRecordingPath(3)
        )
        try insertPrint(in: store, meetingID: printedMeetingID, embedding: basisVector(at: 0))

        let fake = fakeDiarization()
        let service = makeService(store: store, diarize: { _ in fake })

        let candidates = try service.candidates()

        #expect(candidates.count == 1)
        let candidate = try #require(candidates.first)
        #expect(candidate.meetingID == keptMeetingID)
        #expect(candidate.title == "Kept recording")
        #expect(candidate.recordingURL.path == keptPath)
    }

    @Test("a run stores mixed prints and suggestions only")
    func runStoresMixedPrintsAndSuggestions() async throws {
        let fixture = try makeBackfillFixture()

        let report = try await fixture.service.run([fixture.candidate], batchID: "batch-one")

        let prints = try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID)
        #expect(Set(prints.map { $0.speakerLabel }) == Set(["Speaker 1", "Speaker 2"]))
        #expect(prints.allSatisfy { $0.route == .mixed })
        #expect(prints.allSatisfy { $0.batchID == "batch-one" })

        let assignments = try fixture.store.speakerAssignments(meetingID: fixture.meetingID)
        #expect(assignments.count == 1)
        let suggestion = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(suggestion.personID == fixture.personA)
        #expect(suggestion.route == .mixed)
        #expect(suggestion.state == .suggested)
        #expect(suggestion.source == .voice)
        #expect(suggestion.locked == false)
        #expect(suggestion.batchID == "batch-one")

        let displayNames = try fixture.store.speakerDisplayNames(meetingID: fixture.meetingID)
        #expect(displayNames.isEmpty)

        #expect(report.batchID == "batch-one")
        #expect(report.cancelled == false)
        #expect(report.reviewedMeetingIDs == [fixture.meetingID])
        #expect(report.suggestions.count == 1)
        let reported = try #require(report.suggestions.first)
        #expect(reported.meetingID == fixture.meetingID)
        #expect(reported.meetingTitle == "Backfill meeting")
        #expect(reported.route == .mixed)
        #expect(reported.label == "Speaker 1")
        #expect(reported.personID == fixture.personA)
        #expect(reported.displayName == "Person A")
    }

    @Test("undo removes the whole batch, accepts included")
    func undoRemovesTheWholeBatch() async throws {
        let fixture = try makeBackfillFixture()
        _ = try await fixture.service.run([fixture.candidate], batchID: "batch-one")

        let assignmentService = SpeakerAssignmentService(
            store: fixture.store,
            config: { AppConfig() }
        )
        try assignmentService.accept(
            meetingID: fixture.meetingID,
            route: .mixed,
            label: "Speaker 1"
        )

        let acceptedAssignments = try fixture.store.speakerAssignments(meetingID: fixture.meetingID)
        let accepted = try #require(acceptedAssignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(accepted.state == .applied)
        #expect(accepted.locked)

        try fixture.service.undo(batchID: "batch-one")

        let prints = try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID)
        let assignments = try fixture.store.speakerAssignments(meetingID: fixture.meetingID)
        let displayNames = try fixture.store.speakerDisplayNames(meetingID: fixture.meetingID)
        #expect(prints.isEmpty)
        #expect(assignments.isEmpty)
        #expect(displayNames.isEmpty)
    }

    @Test("a locked row survives the run")
    func lockedRowSurvivesTheRun() async throws {
        let store = try makeStore()
        let path = syntheticRecordingPath(1)
        let meetingID = try makeMeeting(
            in: store,
            title: "Locked label",
            transcript: syntheticTranscript(),
            recordingPath: path
        )
        _ = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let personB = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:b",
            name: "Person B"
        )
        let lockedRow = SpeakerAssignment(
            meetingID: meetingID,
            route: .mixed,
            speakerLabel: "Speaker 1",
            personID: personB,
            source: .user,
            state: .applied,
            locked: true
        )
        try store.upsertSpeakerAssignment(lockedRow)

        let fake = fakeDiarization()
        let service = makeService(store: store, diarize: { _ in fake })
        let candidate = SpeakerBackfillCandidate(
            meetingID: meetingID,
            title: "Locked label",
            recordingURL: URL(fileURLWithPath: path)
        )

        let report = try await service.run([candidate], batchID: "batch-locked")

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let kept = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(kept == lockedRow)

        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.contains { $0.speakerLabel == "Speaker 1" } == false)
        #expect(report.suggestions.contains { $0.label == "Speaker 1" } == false)
    }

    @Test("a missing recording is skipped and the batch goes on")
    func missingRecordingIsSkipped() async throws {
        let store = try makeStore()
        let missingPath = syntheticRecordingPath(1)
        let keptPath = syntheticRecordingPath(2)
        let missingMeetingID = try makeMeeting(
            in: store,
            title: "Missing recording",
            transcript: syntheticTranscript(),
            recordingPath: missingPath
        )
        let keptMeetingID = try makeMeeting(
            in: store,
            title: "Second recording",
            transcript: syntheticTranscript(),
            recordingPath: keptPath
        )

        let fake = fakeDiarization()
        let service = makeService(
            store: store,
            diarize: { _ in fake },
            fileExists: { $0.path == keptPath }
        )

        let report = try await service.run(
            [
                SpeakerBackfillCandidate(
                    meetingID: missingMeetingID,
                    title: "Missing recording",
                    recordingURL: URL(fileURLWithPath: missingPath)
                ),
                SpeakerBackfillCandidate(
                    meetingID: keptMeetingID,
                    title: "Second recording",
                    recordingURL: URL(fileURLWithPath: keptPath)
                ),
            ],
            batchID: "batch-skip"
        )

        #expect(report.skippedMeetingIDs == [missingMeetingID])
        #expect(report.reviewedMeetingIDs == [keptMeetingID])

        let missingPrints = try store.speakerVoiceprints(meetingID: missingMeetingID)
        #expect(missingPrints.isEmpty)
        let keptPrints = try store.speakerVoiceprints(meetingID: keptMeetingID)
        #expect(keptPrints.isEmpty == false)
    }

    @Test("cancellation undoes the batch")
    func cancellationUndoesTheBatch() async throws {
        let store = try makeStore()
        // A taught voice gives the first meeting a suggestion, so the rows the
        // cancel removes are not empty to begin with.
        _ = try teach(identifier: "contact:a", name: "Person A", embedding: basisVector(at: 0), in: store)
        let firstPath = syntheticRecordingPath(1)
        let secondPath = syntheticRecordingPath(2)
        let firstMeetingID = try makeMeeting(
            in: store,
            title: "First recording",
            transcript: syntheticTranscript(),
            recordingPath: firstPath
        )
        let secondMeetingID = try makeMeeting(
            in: store,
            title: "Second recording",
            transcript: syntheticTranscript(),
            recordingPath: secondPath
        )

        let fake = fakeDiarization()
        let service = makeService(
            store: store,
            diarize: { url in
                if url.path == secondPath {
                    throw CancellationError()
                }
                return fake
            }
        )

        let report = try await service.run(
            [
                SpeakerBackfillCandidate(
                    meetingID: firstMeetingID,
                    title: "First recording",
                    recordingURL: URL(fileURLWithPath: firstPath)
                ),
                SpeakerBackfillCandidate(
                    meetingID: secondMeetingID,
                    title: "Second recording",
                    recordingURL: URL(fileURLWithPath: secondPath)
                ),
            ],
            batchID: "batch-cancel"
        )

        #expect(report.cancelled)
        #expect(report.reviewedMeetingIDs == [firstMeetingID])
        #expect(report.suggestions.isEmpty)

        for meetingID in [firstMeetingID, secondMeetingID] {
            let prints = try store.speakerVoiceprints(meetingID: meetingID)
            let assignments = try store.speakerAssignments(meetingID: meetingID)
            #expect(prints.isEmpty)
            #expect(assignments.isEmpty)
        }
    }

    @Test("a cancel that lands after the last meeting was read undoes the run")
    func lateCancelInsideTheRunUndoesIt() async throws {
        let fixture = try makeBackfillFixture()
        let fake = fakeDiarization()
        // The operator cancels while the last meeting is read, after the run's last check.
        let service = makeService(store: fixture.store, diarize: { _ in
            withUnsafeCurrentTask { $0?.cancel() }
            return fake
        })
        let candidate = fixture.candidate
        let report = try await Task {
            try await service.run([candidate], batchID: "batch-late")
        }.value

        #expect(report.cancelled)
        // The cancel lands during the read and the meeting still counts as read,
        // so only the undo can explain the empty tables below.
        #expect(report.reviewedMeetingIDs == [fixture.meetingID])
        #expect(report.suggestions.isEmpty)
        let prints = try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID)
        let assignments = try fixture.store.speakerAssignments(meetingID: fixture.meetingID)
        #expect(prints.isEmpty)
        #expect(assignments.isEmpty)
    }

    @Test("a cancel after the run finished but before its report was read undoes the run")
    func cancelAfterFinishUndoesTheRun() async throws {
        let fixture = try makeBackfillFixture()
        let service = fixture.service
        let candidate = fixture.candidate
        let run = Task { try await service.run([candidate], batchID: "batch-unread") }
        let report = try await run.value

        // The run wrote its rows before the cancel, so only the undo can remove them.
        #expect(report.cancelled == false)
        #expect(try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID).isEmpty == false)

        try await fixture.service.cancel(run: run, batchID: "batch-unread")

        let prints = try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID)
        let assignments = try fixture.store.speakerAssignments(meetingID: fixture.meetingID)
        #expect(prints.isEmpty)
        #expect(assignments.isEmpty)
    }

    @Test("cancel removes only its own batch")
    func cancelKeepsOtherBatches() async throws {
        let fixture = try makeBackfillFixture()
        let secondPath = syntheticRecordingPath(2)
        let secondMeetingID = try makeMeeting(
            in: fixture.store,
            title: "Second recording",
            transcript: syntheticTranscript(),
            recordingPath: secondPath
        )
        let second = SpeakerBackfillCandidate(
            meetingID: secondMeetingID,
            title: "Second recording",
            recordingURL: URL(fileURLWithPath: secondPath)
        )
        _ = try await fixture.service.run([second], batchID: "batch-kept")

        let service = fixture.service
        let candidate = fixture.candidate
        let run = Task { try await service.run([candidate], batchID: "batch-unread") }
        _ = try await run.value
        try await fixture.service.cancel(run: run, batchID: "batch-unread")

        let firstPrints = try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID)
        #expect(firstPrints.isEmpty)
        let secondPrints = try fixture.store.speakerVoiceprints(meetingID: secondMeetingID)
        #expect(secondPrints.isEmpty == false)
        #expect(secondPrints.allSatisfy { $0.batchID == "batch-kept" })
    }

    /// What a fake diarizer reads through its own connection, so the test body
    /// can assert it without sharing the store across tasks.
    private final class ObservedStoreState: @unchecked Sendable {
        private let lock = NSLock()
        private var prints = -1
        private var drop: Int32 = -1

        func record(prints: Int, drop: Int32) {
            lock.withLock {
                self.prints = prints
                self.drop = drop
            }
        }

        func snapshot() -> (prints: Int, drop: Int32) {
            lock.withLock { (self.prints, self.drop) }
        }
    }

    /// Prints a meeting holds, counted through a raw connection because a fake
    /// diarizer holds no store.
    private static func printCount(db: OpaquePointer?, meetingID: Int64) -> Int {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        let sql = "SELECT COUNT(*) FROM meeting_speaker_voiceprints WHERE meeting_id = ?"
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK else { return -1 }
        guard sqlite3_bind_int64(statement, 1, meetingID) == SQLITE_OK else { return -1 }
        guard sqlite3_step(statement) == SQLITE_ROW else { return -1 }
        return Int(sqlite3_column_int64(statement, 0))
    }

    @Test("a store failure part way through removes the batch already written")
    func storeFailureUndoesTheBatch() async throws {
        let store = try makeStore()
        _ = try teach(identifier: "contact:a", name: "Person A", embedding: basisVector(at: 0), in: store)
        let firstPath = syntheticRecordingPath(1)
        let secondPath = syntheticRecordingPath(2)
        let firstMeetingID = try makeMeeting(
            in: store,
            title: "First recording",
            transcript: syntheticTranscript(),
            recordingPath: firstPath
        )
        let secondMeetingID = try makeMeeting(
            in: store,
            title: "Second recording",
            transcript: syntheticTranscript(),
            recordingPath: secondPath
        )

        let fake = fakeDiarization()
        let databasePath = store.resolvedDatabaseURL.path
        let observed = ObservedStoreState()
        let service = makeService(
            store: store,
            diarize: { url in
                // Losing a table the run reads after its prints are stored makes the
                // second meeting fail with a store error, not a skip.
                if url.path == secondPath {
                    var db: OpaquePointer?
                    guard sqlite3_open(databasePath, &db) == SQLITE_OK else { return fake }
                    defer { sqlite3_close(db) }
                    // The failure waits until the first meeting's prints are on disk,
                    // so the undo has a batch to remove.
                    let prints = Self.printCount(db: db, meetingID: firstMeetingID)
                    let drop = sqlite3_exec(db, "DROP TABLE meeting_speaker_rejections", nil, nil, nil)
                    observed.record(prints: prints, drop: drop)
                }
                return fake
            }
        )

        await #expect(throws: (any Error).self) {
            _ = try await service.run(
                [
                    SpeakerBackfillCandidate(
                        meetingID: firstMeetingID,
                        title: "First recording",
                        recordingURL: URL(fileURLWithPath: firstPath)
                    ),
                    SpeakerBackfillCandidate(
                        meetingID: secondMeetingID,
                        title: "Second recording",
                        recordingURL: URL(fileURLWithPath: secondPath)
                    ),
                ],
                batchID: "batch-failed"
            )
        }

        // The undo only proves itself if the batch already held rows when the
        // store failed, so both facts are read from inside the fake diarizer.
        let seen = observed.snapshot()
        #expect(seen.drop == SQLITE_OK)
        #expect(seen.prints == 2)

        for meetingID in [firstMeetingID, secondMeetingID] {
            #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)
            #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        }
    }

    @Test("voice memory off writes nothing")
    func voiceMemoryOffWritesNothing() async throws {
        let store = try makeStore()
        let path = syntheticRecordingPath(1)
        let meetingID = try makeMeeting(
            in: store,
            title: "Voice memory off",
            transcript: syntheticTranscript(),
            recordingPath: path
        )
        _ = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )

        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = false
        let fake = fakeDiarization()
        let service = makeService(store: store, config: config, diarize: { _ in fake })
        let candidate = SpeakerBackfillCandidate(
            meetingID: meetingID,
            title: "Voice memory off",
            recordingURL: URL(fileURLWithPath: path)
        )

        let report = try await service.run([candidate], batchID: "batch-off")

        #expect(report.suggestions.isEmpty)
        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(prints.isEmpty)
        #expect(assignments.isEmpty)
    }

    @Test("label lines are timed from the timeline start")
    func labelLinesAreTimedFromTimelineStart() throws {
        let utc = try #require(TimeZone(identifier: "UTC"))
        var components = DateComponents()
        components.year = 2024
        components.month = 6
        components.day = 1
        components.hour = 10
        components.minute = 0
        components.second = 0
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let timelineStart = try #require(calendar.date(from: components))
        let transcript = """
        [10:00:05] Speaker 1: one
        no stamp here
        [10:00:30] Others: two
        [09:59:59] Speaker 2: three
        """

        let lines = SpeakerBackfillService.labelLines(
            transcript: transcript,
            timelineStart: timelineStart,
            timeZone: utc
        )

        #expect(lines.map { $0.label } == ["Speaker 1", "Others", "Speaker 2"])
        #expect(lines.map { $0.start } == [5, 30, 86399])
    }
}
