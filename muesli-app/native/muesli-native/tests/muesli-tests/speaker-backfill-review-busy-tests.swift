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
    private func makeController() throws -> MuesliController {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("backfill-busy-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: root.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: root)
        configStore.save(AppConfig())
        return MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store, configStore: configStore)
    }

    @Test("Cancel keeps the review busy until the undo of its run ends")
    func cancelKeepsReviewBusyUntilUndoEnds() async throws {
        let gate = BusyUndoGate()
        // The undo waits for the run to end before it holds, so the reads below happen when
        // only the undo is left unfinished.
        let model = SpeakerBackfillReviewModel(
            controller: try makeController(),
            cancelUndo: { run, _ in
                _ = try? await run.value
                await gate.hold()
            }
        )

        // No suspension between the two calls, so Cancel reaches a run still in flight.
        model.start()
        model.cancel()

        #expect(model.isWorking, "Start must stay off while the cancelled run is undone")

        var isHeld = false
        let holdDeadline = Date().addingTimeInterval(30)
        while !isHeld, Date() < holdDeadline {
            isHeld = await gate.isHolding
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(isHeld, "The undo of the cancelled run must reach its hold")

        // Gives state work the finished run schedules a chance to land before the read.
        try await Task.sleep(for: .milliseconds(200))
        #expect(model.isWorking, "A finished run must leave Start off until its undo ends")

        await gate.release()

        // The run is detached at utility priority, so a busy test host can hold it for seconds.
        // The loop still ends as soon as the undo does.
        var isDone = false
        let deadline = Date().addingTimeInterval(30)
        while !isDone, Date() < deadline {
            isDone = !model.isWorking
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(!model.isWorking)
        #expect(model.errorMessage == nil)
    }
}
