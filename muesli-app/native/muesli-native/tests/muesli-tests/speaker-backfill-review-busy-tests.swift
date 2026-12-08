// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Review Busy Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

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
        let model = SpeakerBackfillReviewModel(controller: try makeController())

        // No suspension between the two calls, so Cancel reaches a run still in flight.
        model.start()
        model.cancel()

        #expect(model.isWorking, "Start must stay off while the cancelled run is undone")

        // The run is detached at utility priority, so a busy test host can hold it for seconds.
        // The loop still ends as soon as the undo does.
        let deadline = Date().addingTimeInterval(30)
        while model.isWorking, Date() < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }

        #expect(!model.isWorking)
        #expect(model.errorMessage == nil)
    }
}
