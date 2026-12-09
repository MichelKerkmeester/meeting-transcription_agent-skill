// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Review Busy Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

/// Holds the undo of a cancelled run open, so a test can read the busy flag while it runs.
private actor BusyUndoGate {
    private(set) var isHolding = false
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
}

@MainActor
@Suite("Speaker backfill review busy", .serialized)
struct SpeakerBackfillReviewBusyTests {
    private func makeFixture() throws -> (controller: MuesliController, store: DictationStore) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("backfill-busy-\(UUID().uuidString)", isDirectory: true)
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

    /// The recording path is never created, so the run skips the meeting instead of reaching
    /// a diarizer, and the review still counts it as something to review.
    private func seedCandidate(in store: DictationStore) throws {
        let start = Date(timeIntervalSince1970: 1_775_000_000)
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("synthetic-missing-" + UUID().uuidString + ".m4a")
            .path
        _ = try store.insertMeeting(
            title: "Synthetic meeting",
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

    @Test("Cancel keeps the review busy until the undo of its run ends")
    func cancelKeepsReviewBusyUntilUndoEnds() async throws {
        let fixture = try makeFixture()
        try seedCandidate(in: fixture.store)
        let gate = BusyUndoGate()
        // The undo waits for the run to end before it holds, so the reads below happen when
        // only the undo is left unfinished.
        let model = SpeakerBackfillReviewModel(
            controller: fixture.controller,
            cancelUndo: { run, _ in
                _ = try? await run.value
                await gate.hold()
            }
        )

        await model.loadCandidates()
        try #require(model.candidateCount == 1, "The seeded meeting must be offered for review")
        try #require(model.canStart, "Start must be offered while nothing runs")

        // No suspension between the two calls, so Cancel reaches a run still in flight.
        model.start()
        model.cancel()

        #expect(model.isWorking, "Start must stay off while the cancelled run is undone")
        #expect(!model.canStart, "The Start button must stay off while the cancelled run is undone")

        // The hold is reached only after the run it undoes ended, so the reads below happen
        // once the finished run's completion work has had the main actor.
        var isHeld = await gate.isHolding
        let holdDeadline = Date().addingTimeInterval(30)
        while !isHeld, Date() < holdDeadline {
            try await Task.sleep(for: .milliseconds(20))
            isHeld = await gate.isHolding
        }
        try #require(isHeld, "The undo of the cancelled run must reach its hold")

        #expect(model.report == nil, "A cancelled run must not file a report")
        #expect(model.phase == .idle, "A cancelled run must not show as finished")
        #expect(model.isWorking, "A finished run must leave Start off until its undo ends")
        #expect(!model.canStart, "A finished run must leave the Start button off until its undo ends")

        await gate.release()

        // The run is detached at utility priority, so a busy test host can hold it for seconds.
        // The loop still ends as soon as the undo does.
        var isDone = !model.isWorking
        let deadline = Date().addingTimeInterval(30)
        while !isDone, Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
            isDone = !model.isWorking
        }

        #expect(!model.isWorking)
        #expect(model.canStart, "Start must come back once the undo ends")
        #expect(model.errorMessage == nil)
    }
}
