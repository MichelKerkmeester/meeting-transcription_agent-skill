// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Review Start Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

private actor UndoGate {
    private var entered = false
    private var released = false
    private var entryWaiters: [CheckedContinuation<Void, Never>] = []
    private var releaseWaiters: [CheckedContinuation<Void, Never>] = []

    func hold() async {
        entered = true
        entryWaiters.forEach { $0.resume() }
        entryWaiters.removeAll()
        guard !released else { return }
        await withCheckedContinuation { releaseWaiters.append($0) }
    }

    func waitUntilEntered() async {
        guard !entered else { return }
        await withCheckedContinuation { entryWaiters.append($0) }
    }

    func release() {
        released = true
        releaseWaiters.forEach { $0.resume() }
        releaseWaiters.removeAll()
    }
}

private struct SyntheticUndoFailure: Error {}

@MainActor
@Suite("Speaker backfill review start", .serialized)
struct SpeakerBackfillReviewStartTests {
    private func makeController() throws -> (controller: MuesliController, store: DictationStore) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("backfill-start-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: root.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: root)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store, configStore: configStore)
        return (controller: controller, store: store)
    }

    /// The recording path is never created, so the real run skips this meeting
    /// instead of reaching a diarizer.
    private func seedCandidate(in store: DictationStore) throws {
        let start = Date(timeIntervalSince1970: 1_775_000_000)
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("synthetic-missing-\(UUID().uuidString).m4a")
            .path
        _ = try store.insertMeeting(
            title: "Backfill meeting",
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(80),
            rawTranscript: "[10:00:00] Speaker 1: synthetic line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: missing
        )
    }

    private func waitUntilIdle(_ model: SpeakerBackfillReviewModel) async throws {
        // The run is detached at utility priority, so a busy test host can hold it for seconds.
        // The loop still ends as soon as the undo does.
        let deadline = Date().addingTimeInterval(30)
        while model.isWorking, Date() < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        // A model still busy at the cap fails here instead of running the test on.
        try #require(!model.isWorking, "The review was still working when its 30 second deadline ran out")
    }

    @Test("Start stays off after Cancel until the undo finishes")
    func startStaysOffAfterCancelUntilUndoFinishes() async throws {
        let fixture = try makeController()
        try seedCandidate(in: fixture.store)
        let gate = UndoGate()
        let model = SpeakerBackfillReviewModel(
            controller: fixture.controller,
            cancelUndo: { run, _ in
                run.cancel()
                await gate.hold()
            }
        )

        await model.loadCandidates()
        try #require(model.candidateCount == 1)
        try #require(model.canStart)

        model.start()
        model.cancel()

        #expect(!model.canStart)
        await gate.waitUntilEntered()
        #expect(!model.canStart)
        #expect(model.isWorking)

        model.start()
        #expect(model.phase == .idle)
        #expect(model.isWorking)

        // A refused Start leaves nothing running, so a pass that did start would
        // file its report while the undo is still held.
        try await Task.sleep(for: .milliseconds(500))
        #expect(model.phase == .idle, "A refused Start must not begin a second pass")
        #expect(model.report == nil, "A refused Start must not file a report")

        await gate.release()
        try await waitUntilIdle(model)

        #expect(model.canStart)
        #expect(model.errorMessage == nil)
        #expect(model.phase == .idle, "The pass under the held undo reached the review")
        #expect(model.report == nil, "The pass under the held undo filed a report")
    }

    @Test("Start comes back after an undo that fails")
    func startComesBackAfterFailedUndo() async throws {
        let fixture = try makeController()
        try seedCandidate(in: fixture.store)
        let gate = UndoGate()
        let model = SpeakerBackfillReviewModel(
            controller: fixture.controller,
            cancelUndo: { run, _ in
                run.cancel()
                await gate.hold()
                throw SyntheticUndoFailure()
            }
        )

        await model.loadCandidates()
        try #require(model.candidateCount == 1)
        try #require(model.canStart)

        model.start()
        model.cancel()

        await gate.waitUntilEntered()
        #expect(!model.canStart)

        await gate.release()
        try await waitUntilIdle(model)

        #expect(model.canStart)
        #expect(model.errorMessage == "The review could not be undone.")
    }

    @Test("A reopened review keeps Start off until the earlier undo finishes")
    func reopenedReviewWaitsForEarlierUndo() async throws {
        let fixture = try makeController()
        try seedCandidate(in: fixture.store)
        let gate = UndoGate()
        let first = SpeakerBackfillReviewModel(
            controller: fixture.controller,
            cancelUndo: { run, _ in
                run.cancel()
                await gate.hold()
            }
        )
        await first.loadCandidates()
        try #require(first.canStart)
        first.start()
        first.cancel()
        await gate.waitUntilEntered()

        // Closing the sheet frees its model, and reopening it builds a new one.
        let reopened = SpeakerBackfillReviewModel(controller: fixture.controller)
        await reopened.loadCandidates()
        #expect(reopened.isWorking)
        #expect(!reopened.canStart)

        await gate.release()
        try await waitUntilIdle(reopened)
        #expect(!reopened.isWorking)
        #expect(reopened.canStart)
    }
}
