// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Last Review Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

/// A statement the raw connection could not run, raised so a store write fails on purpose.
private enum SyntheticSQLFailure: Error {
    case statement
}

/// Holds the diarizer of a pass until the test releases it, so a pass can be cancelled
/// while it is still in flight.
private actor DiarizeCancellationGate {
    private var isHolding = false
    private var isReleased = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func hold() async {
        isHolding = true
        guard !isReleased else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func release() {
        isReleased = true
        let waiting = waiters
        waiters.removeAll()
        for waiter in waiting { waiter.resume() }
    }

    /// A hold that never comes must fail the test, so the wait gives up at the deadline.
    func waitUntilHolding(within seconds: Double = 30) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while !isHolding, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return isHolding
    }
}

/// A unit vector keeps two synthetic voices either identical or far apart.
private func syntheticBasisVector(at index: Int) -> [Float] {
    var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
    values[index] = 1
    return values
}

/// Two speakers alternate every twenty seconds, and each carries a distinct voice, so a
/// taught person is proposed for exactly one of them.
private func syntheticDiarization() -> SpeakerBackfillDiarization {
    (
        segments: [
            (speakerID: "a", start: 0, end: 20),
            (speakerID: "b", start: 20, end: 40),
            (speakerID: "a", start: 40, end: 60),
            (speakerID: "b", start: 60, end: 80),
        ],
        prints: [
            "a": SpeakerPrint(
                embedding: syntheticBasisVector(at: 0),
                speechSeconds: 20,
                longestStart: 0,
                longestEnd: 20
            ),
            "b": SpeakerPrint(
                embedding: syntheticBasisVector(at: 9),
                speechSeconds: 20,
                longestStart: 0,
                longestEnd: 20
            ),
        ]
    )
}

/// Four labelled lines twenty seconds apart, so a pass stores a print for each label of a
/// meeting and has a span to align the diarized speakers with.
private func syntheticTranscript(start: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "HH:mm:ss"
    let labels = ["Speaker 1", "Speaker 2", "Speaker 1", "Speaker 2"]
    return labels.enumerated().map { index, label in
        let stamp = formatter.string(from: start.addingTimeInterval(Double(index) * 20))
        return "[\(stamp)] \(label): synthetic line \(index + 1)"
    }.joined(separator: "\n")
}

@Suite("The last older-meetings review stays undoable after its sheet closes", .serialized)
@MainActor
struct SpeakerBackfillLastReviewTests {
    private func makeFixture() throws -> (controller: MuesliController, store: DictationStore, root: URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("backfill-last-review-\(UUID().uuidString)", isDirectory: true)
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
        return (controller: controller, store: store, root: root)
    }

    /// A person learns a voice only from a print the user confirmed, so every teaching
    /// meeting carries its own print and its own confirmation.
    private func teachVoice(
        in store: DictationStore,
        name: String,
        identifier: String,
        embedding: [Float]
    ) throws -> String {
        let start = Date(timeIntervalSince1970: 1_774_000_000)
        let meetingID = try store.insertMeeting(
            title: "Synthetic teaching meeting",
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(80),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: nil
        )
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: identifier,
                displayName: name,
                emailAddress: nil
            )
        )
        let matches = try store.searchMeetingPeople(query: name)
        let personID = try #require(matches.first { $0.displayName == name }?.personID)
        _ = try store.insertSpeakerVoiceprints([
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
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .mixed,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    /// A kept recording that exists on disk lets a pass reach its diarizer, and the time
    /// stamped transcript gives the labels a span to align with.
    private func seedReviewCandidate(
        in store: DictationStore,
        root: URL,
        title: String,
        start: Date
    ) throws -> Int64 {
        let recording = root.appendingPathComponent("synthetic-recording-\(UUID().uuidString).m4a")
        try Data("synthetic audio".utf8).write(to: recording)
        return try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(80),
            rawTranscript: syntheticTranscript(start: start),
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recording.path
        )
    }

    private func makeModel(
        controller: MuesliController,
        registry: SpeakerBackfillLastReviews
    ) -> SpeakerBackfillReviewModel {
        SpeakerBackfillReviewModel(
            controller: controller,
            diarize: { _ in syntheticDiarization() },
            lastReviews: registry
        )
    }

    /// The sheet builds its model from the controller alone, so this leaves the registry
    /// at its default and only fixes the diarization.
    private func makeSheetModel(controller: MuesliController) -> SpeakerBackfillReviewModel {
        SpeakerBackfillReviewModel(
            controller: controller,
            diarize: { _ in syntheticDiarization() }
        )
    }

    /// A second pass whose diarizer reports the cancellation the service treats as a
    /// stopped run.
    private func makeCancellingModel(
        controller: MuesliController,
        registry: SpeakerBackfillLastReviews,
        gate: DiarizeCancellationGate
    ) -> SpeakerBackfillReviewModel {
        SpeakerBackfillReviewModel(
            controller: controller,
            diarize: { _ -> SpeakerBackfillDiarization in
                await gate.hold()
                throw CancellationError()
            },
            lastReviews: registry
        )
    }

    /// The run is detached, so a busy host can take seconds to deliver its report.
    private func waitUntilFinished(_ model: SpeakerBackfillReviewModel) async -> Bool {
        let deadline = Date().addingTimeInterval(30)
        while model.report == nil, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        guard model.report != nil else {
            Issue.record("The review filed no report in thirty seconds")
            return false
        }
        return true
    }

    /// The report of a pass that has finished, so a test never reads a review in flight.
    private func runPass(_ model: SpeakerBackfillReviewModel) async -> SpeakerBackfillReport? {
        await model.loadCandidates()
        guard model.canStart else {
            Issue.record("The seeded meeting was not offered for review")
            return nil
        }
        model.start()
        guard await waitUntilFinished(model) else { return nil }
        return model.report
    }

    private func runSQL(_ sql: String, atDatabase path: String) throws {
        var db: OpaquePointer?
        guard sqlite3_open(path, &db) == SQLITE_OK else {
            sqlite3_close(db)
            throw SyntheticSQLFailure.statement
        }
        defer { sqlite3_close(db) }
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw SyntheticSQLFailure.statement
        }
    }

    /// The undo deletes the prints of a batch before it deletes their names, so a refusal
    /// here keeps the whole review in place.
    private func installPrintDeleteFailure(atDatabase path: String, batchID: String) throws {
        try runSQL(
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

    private func dropPrintDeleteFailure(atDatabase path: String) throws {
        try runSQL("DROP TRIGGER synthetic_batch_print_delete_failure", atDatabase: path)
    }

    @Test("A finished pass files its report under its database")
    func finishedPassFilesItsReport() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        let meetingID = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let model = makeModel(controller: fixture.controller, registry: registry)

        guard let report = await runPass(model) else { return }

        #expect(model.phase == .finished, "A delivered report must show the review as finished")
        #expect(report.reviewedMeetingIDs.contains(meetingID), "The pass must have reviewed the seeded meeting")
        let entry = try #require(registry.entry(for: fixture.store.resolvedDatabaseURL))
        #expect(entry.report.batchID == report.batchID, "The filed report must be the pass that finished")
        #expect(entry.decisions.isEmpty, "A pass without a decision must file no decision")
    }

    @Test("Closing the sheet keeps the last review, its entry and its rows")
    func closingTheSheetKeepsTheLastReview() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        let meetingID = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let model = makeModel(controller: fixture.controller, registry: registry)

        guard let report = await runPass(model) else { return }

        model.sheetClosed()

        let entry = try #require(
            registry.entry(for: fixture.store.resolvedDatabaseURL),
            "Closing the sheet must keep the undo of its review"
        )
        #expect(entry.report.batchID == report.batchID, "The kept entry must describe the review that wrote the rows")
        let prints = try fixture.store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.contains { $0.batchID == report.batchID }, "Closing the sheet must keep the prints of the review")
        let names = try fixture.store.speakerAssignments(meetingID: meetingID)
        #expect(names.contains { $0.batchID == report.batchID }, "Closing the sheet must keep the names of the review")
    }

    @Test("The sheet files its review in the registry the default initializer picks")
    func sheetFilesItsReviewInTheDefaultRegistry() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        let meetingID = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let databaseURL = fixture.store.resolvedDatabaseURL
        // The shared entry outlives this test, so it is removed however the test ends.
        defer { SpeakerBackfillLastReviews.shared.clear(for: databaseURL) }
        let model = makeSheetModel(controller: fixture.controller)

        guard let report = await runPass(model) else { return }

        model.sheetClosed()

        let entry = try #require(
            SpeakerBackfillLastReviews.shared.entry(for: databaseURL),
            "A sheet built without a registry must file its review where the page reads it"
        )
        #expect(
            entry.report.batchID == report.batchID,
            "The shared entry must describe the review that wrote the rows"
        )
        let prints = try fixture.store.speakerVoiceprints(meetingID: meetingID)
        #expect(
            prints.contains { $0.batchID == report.batchID },
            "The handoff to the shared registry must leave the prints of the review in place"
        )
        let names = try fixture.store.speakerAssignments(meetingID: meetingID)
        #expect(
            names.contains { $0.batchID == report.batchID },
            "The handoff to the shared registry must leave the names of the review in place"
        )
    }

    @Test("The page reads its row from the same shared registry")
    func pageReadsTheSharedRegistry() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        _ = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        // The page keys its undo row by the database of the controller it renders for.
        let pageDatabaseURL = fixture.controller.speakerIdentityStore.resolvedDatabaseURL
        defer { SpeakerBackfillLastReviews.shared.clear(for: pageDatabaseURL) }
        let model = makeSheetModel(controller: fixture.controller)

        guard let report = await runPass(model) else { return }

        let entry = try #require(
            SpeakerBackfillLastReviews.shared.entry(for: pageDatabaseURL),
            "The page reads the shared registry, so the sheet must file its review there"
        )
        #expect(entry.report.batchID == report.batchID, "The page must read the batch the sheet wrote")
        #expect(
            SpeakerBackfillLastReviews().entry(for: pageDatabaseURL) == nil,
            "A registry of its own holds nothing, so page and sheet must share one object"
        )
    }

    @Test("Undo from the registry removes the rows of the review")
    func registryUndoRemovesTheRows() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        let meetingID = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let model = makeModel(controller: fixture.controller, registry: registry)

        guard (await runPass(model)) != nil else { return }
        model.sheetClosed()

        let undone = await registry.undo(for: fixture.store.resolvedDatabaseURL, config: fixture.controller.config)
        #expect(undone, "The registry must undo a review whose sheet closed")

        let prints = try fixture.store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.isEmpty, "The undo left the prints of the review behind")
        let names = try fixture.store.speakerAssignments(meetingID: meetingID)
        #expect(names.isEmpty, "The undo left the names of the review behind")
        #expect(
            registry.entry(for: fixture.store.resolvedDatabaseURL) == nil,
            "An undone review must leave no entry"
        )
    }

    @Test("The undo of the registry honours the decisions of the review")
    func registryUndoHonoursDecisions() async throws {
        let fixture = try makeFixture()
        let personA = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        let personB = try teachVoice(
            in: fixture.store, name: "Person B", identifier: "contact:person-b",
            embedding: syntheticBasisVector(at: 9)
        )
        let meetingID = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        // A rejection on a label the review never rejects must survive its undo.
        try fixture.store.addSpeakerRejection(
            meetingID: meetingID,
            route: .mixed,
            label: "Speaker 1",
            personID: personB
        )
        let registry = SpeakerBackfillLastReviews()
        let model = makeModel(controller: fixture.controller, registry: registry)

        guard let report = await runPass(model) else { return }

        try #require(report.suggestions.count == 2, "The pass must propose one name per taught voice")
        let accepted = try #require(report.suggestions.first { $0.label == "Speaker 1" })
        let rejected = try #require(report.suggestions.first { $0.label == "Speaker 2" })
        #expect(accepted.personID == personA, "Speaker 1 carries the first taught voice")
        #expect(rejected.personID == personB, "Speaker 2 carries the second taught voice")

        await model.accept(accepted)
        await model.reject(rejected)
        #expect(model.decisions[accepted.id] == true, "The accepted suggestion must be recorded")
        #expect(model.decisions[rejected.id] == false, "The rejected suggestion must be recorded")

        model.sheetClosed()

        let filed = try #require(
            registry.entry(for: fixture.store.resolvedDatabaseURL),
            "Closing the sheet must keep the decisions of its review"
        )
        #expect(filed.decisions[accepted.id] == true, "The entry must keep the accepted decision")
        #expect(filed.decisions[rejected.id] == false, "The entry must keep the rejected decision")

        let undone = await registry.undo(for: fixture.store.resolvedDatabaseURL, config: fixture.controller.config)
        #expect(undone, "The undo of a decided review must go through")

        let names = try fixture.store.speakerAssignments(meetingID: meetingID)
        #expect(names.isEmpty, "The undo left a name, including the one accepted in the review")
        let prints = try fixture.store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.isEmpty, "The undo left a print of the review")
        let rejections = try fixture.store.speakerRejections(meetingID: meetingID)
        #expect(
            rejections["Speaker 2"]?.contains(personB) != true,
            "The undo left the rejection the review recorded"
        )
        #expect(
            rejections["Speaker 1"]?.contains(personB) == true,
            "The undo removed a rejection the review never recorded"
        )
        #expect(
            registry.entry(for: fixture.store.resolvedDatabaseURL) == nil,
            "An undone review must leave no entry"
        )
    }

    @Test("The undo of the sheet clears the entry of its review")
    func sheetUndoClearsTheEntry() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        let meetingID = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let model = makeModel(controller: fixture.controller, registry: registry)

        guard (await runPass(model)) != nil else { return }

        await model.undo()

        #expect(
            registry.entry(for: fixture.store.resolvedDatabaseURL) == nil,
            "A review undone from its sheet must leave no entry"
        )
        #expect(model.report == nil, "An undone review must leave nothing to show")
        let prints = try fixture.store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.isEmpty, "The undo left the prints of the review behind")
    }

    @Test("A refused undo keeps the entry so it can be asked again")
    func refusedUndoKeepsTheEntry() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        let personB = try teachVoice(
            in: fixture.store, name: "Person B", identifier: "contact:person-b",
            embedding: syntheticBasisVector(at: 9)
        )
        let meetingID = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let model = makeModel(controller: fixture.controller, registry: registry)

        guard let report = await runPass(model) else { return }
        let rejected = try #require(
            report.suggestions.first { $0.label == "Speaker 2" },
            "The pass must propose the second taught voice so the undo has a rejection to remove"
        )
        await model.reject(rejected)
        #expect(model.decisions[rejected.id] == false, "The rejected suggestion must be recorded")
        model.sheetClosed()

        let databaseURL = fixture.store.resolvedDatabaseURL
        try installPrintDeleteFailure(atDatabase: databaseURL.path, batchID: report.batchID)

        let refused = await registry.undo(for: databaseURL, config: fixture.controller.config)
        #expect(!refused, "A store that refused the delete must report the undo as failed")
        let kept = try #require(
            registry.entry(for: databaseURL),
            "A failed undo must keep the entry so it can be asked again"
        )
        #expect(
            kept.report.batchID == report.batchID,
            "A failed undo must keep the entry of the review it could not remove"
        )
        #expect(
            kept.decisions[rejected.id] == false,
            "A failed undo must keep the rejection it still has to remove"
        )
        let keptPrints = try fixture.store.speakerVoiceprints(meetingID: meetingID)
        #expect(
            keptPrints.contains { $0.batchID == report.batchID },
            "A failed undo must keep the rows of its review"
        )
        let keptRejections = try fixture.store.speakerRejections(meetingID: meetingID)
        #expect(
            keptRejections["Speaker 2"]?.contains(personB) == true,
            "A refused print delete must roll back the rejection the undo removed first"
        )

        try dropPrintDeleteFailure(atDatabase: databaseURL.path)

        let undone = await registry.undo(for: databaseURL, config: fixture.controller.config)
        #expect(undone, "The undo must go through once the store accepts the delete")
        #expect(registry.entry(for: databaseURL) == nil, "An undone review must leave no entry")
        let prints = try fixture.store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.isEmpty, "The undo left the prints of the review behind")
        let rejections = try fixture.store.speakerRejections(meetingID: meetingID)
        #expect(
            rejections["Speaker 2"]?.contains(personB) != true,
            "The retried undo left the rejection the review recorded"
        )
    }

    @Test("A newer finished pass replaces the entry of the older one")
    func newerPassReplacesTheEntry() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        _ = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic first meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let firstModel = makeModel(controller: fixture.controller, registry: registry)

        guard let firstReport = await runPass(firstModel) else { return }
        let firstEntry = try #require(registry.entry(for: fixture.store.resolvedDatabaseURL))
        #expect(firstEntry.report.batchID == firstReport.batchID, "The first pass must file its own report")

        _ = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic second meeting",
            start: Date(timeIntervalSince1970: 1_775_003_600)
        )
        let secondModel = makeModel(controller: fixture.controller, registry: registry)

        guard let secondReport = await runPass(secondModel) else { return }
        #expect(secondReport.batchID != firstReport.batchID, "Each pass must carry its own batch")
        let secondEntry = try #require(
            registry.entry(for: fixture.store.resolvedDatabaseURL),
            "The second pass must file its report"
        )
        #expect(
            secondEntry.report.batchID == secondReport.batchID,
            "The entry must describe the newest finished pass"
        )
    }

    @Test("Two databases keep a review of their own in one registry")
    func registryKeysReviewsByDatabase() async throws {
        let first = try makeFixture()
        let second = try makeFixture()
        _ = try teachVoice(
            in: first.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        _ = try seedReviewCandidate(
            in: first.store, root: first.root,
            title: "Synthetic first meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        _ = try teachVoice(
            in: second.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        _ = try seedReviewCandidate(
            in: second.store, root: second.root,
            title: "Synthetic second meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let firstURL = first.store.resolvedDatabaseURL
        let secondURL = second.store.resolvedDatabaseURL
        #expect(firstURL != secondURL, "The two fixtures must use different databases for the keying to matter")

        let firstModel = makeModel(controller: first.controller, registry: registry)
        guard let firstReport = await runPass(firstModel) else { return }
        let secondModel = makeModel(controller: second.controller, registry: registry)
        guard let secondReport = await runPass(secondModel) else { return }

        #expect(
            registry.entry(for: firstURL)?.report.batchID == firstReport.batchID,
            "The first database must keep the review it filed"
        )
        #expect(
            registry.entry(for: secondURL)?.report.batchID == secondReport.batchID,
            "A review filed for one database replaced the review of another"
        )

        registry.clear(for: firstURL)

        #expect(registry.entry(for: firstURL) == nil, "A cleared database must hold no review")
        #expect(
            registry.entry(for: secondURL)?.report.batchID == secondReport.batchID,
            "Clearing one database dropped the review of another"
        )
    }

    @Test("A cancelled pass does not replace the entry of the review before it")
    func cancelledPassKeepsTheEntry() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        _ = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic first meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let firstModel = makeModel(controller: fixture.controller, registry: registry)

        guard let firstReport = await runPass(firstModel) else { return }

        _ = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic second meeting",
            start: Date(timeIntervalSince1970: 1_775_003_600)
        )
        let gate = DiarizeCancellationGate()
        let secondModel = makeCancellingModel(controller: fixture.controller, registry: registry, gate: gate)

        await secondModel.loadCandidates()
        guard secondModel.canStart else {
            Issue.record("The second meeting was not offered for review")
            return
        }
        secondModel.start()
        let reachedHold = await gate.waitUntilHolding()
        guard reachedHold else {
            Issue.record("The second pass never reached its diarizer")
            return
        }
        await gate.release()
        guard await waitUntilFinished(secondModel) else { return }

        #expect(secondModel.report?.cancelled == true, "The second pass must end as a cancelled run")
        let entry = try #require(
            registry.entry(for: fixture.store.resolvedDatabaseURL),
            "A cancelled pass must not drop the entry of the review before it"
        )
        #expect(
            entry.report.batchID == firstReport.batchID,
            "A cancelled pass replaced the entry of the review before it"
        )
    }

    @Test("The undo of a cancelled pass leaves the entry of the review before it")
    func cancelledPassUndoKeepsTheEarlierEntry() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        _ = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic first meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let firstModel = makeModel(controller: fixture.controller, registry: registry)

        guard let firstReport = await runPass(firstModel) else { return }

        _ = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic second meeting",
            start: Date(timeIntervalSince1970: 1_775_003_600)
        )
        let gate = DiarizeCancellationGate()
        let secondModel = makeCancellingModel(controller: fixture.controller, registry: registry, gate: gate)

        await secondModel.loadCandidates()
        guard secondModel.canStart else {
            Issue.record("The second meeting was not offered for review")
            return
        }
        secondModel.start()
        let reachedHold = await gate.waitUntilHolding()
        guard reachedHold else {
            Issue.record("The second pass never reached its diarizer")
            return
        }
        await gate.release()
        guard await waitUntilFinished(secondModel) else { return }
        #expect(secondModel.report?.cancelled == true, "The second pass must end as a cancelled run")

        let databaseURL = fixture.store.resolvedDatabaseURL
        #expect(
            registry.entry(for: databaseURL)?.report.batchID == firstReport.batchID,
            "A cancelled pass must not take the entry of the review before it"
        )

        await secondModel.undo()

        let kept = try #require(
            registry.entry(for: databaseURL),
            "The undo of a cancelled pass dropped the entry of the review before it"
        )
        #expect(
            kept.report.batchID == firstReport.batchID,
            "The undo of a cancelled pass must leave the entry of the earlier review"
        )
        #expect(secondModel.report == nil, "An undone pass must leave nothing to show")
    }

    @Test("A database whose review is undone has nothing left to undo")
    func noEntryMeansNoUndo() async throws {
        let fixture = try makeFixture()
        _ = try teachVoice(
            in: fixture.store, name: "Person A", identifier: "contact:person-a",
            embedding: syntheticBasisVector(at: 0)
        )
        let meetingID = try seedReviewCandidate(
            in: fixture.store, root: fixture.root,
            title: "Synthetic review meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let registry = SpeakerBackfillLastReviews()
        let model = makeModel(controller: fixture.controller, registry: registry)
        let databaseURL = fixture.store.resolvedDatabaseURL

        guard (await runPass(model)) != nil else { return }
        model.sheetClosed()
        let removed = await registry.undo(for: databaseURL, config: fixture.controller.config)
        #expect(removed, "The first undo must remove the review of the pass")
        #expect(registry.entry(for: databaseURL) == nil, "An undone review must leave no entry")

        // A print of a batch this registry never filed stands in for rows an undo must not touch.
        _ = try fixture.store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: "Speaker 1",
                speakerKey: "mixed:a",
                embedding: syntheticBasisVector(at: 3),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 20,
                batchID: "synthetic-other-batch"
            )
        ])

        let undone = await registry.undo(for: databaseURL, config: fixture.controller.config)

        #expect(!undone, "A database without an entry has no review to undo")
        #expect(
            registry.entry(for: databaseURL) == nil,
            "A refused undo must not create an entry"
        )
        let prints = try fixture.store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.count == 1, "A refused undo must write nothing")
        #expect(
            prints.first?.batchID == "synthetic-other-batch",
            "A refused undo must leave the rows of another batch as they were"
        )
    }
}
