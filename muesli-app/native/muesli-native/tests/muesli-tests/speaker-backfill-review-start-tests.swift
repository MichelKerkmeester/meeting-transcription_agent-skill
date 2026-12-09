// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Review Start Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

/// Holds every call until the test releases it and counts the entries, so a call
/// that must not happen shows up in the count rather than in a fixed sleep.
private actor HoldGate {
    private(set) var entries = 0
    private var released = false
    private var releaseWaiters: [CheckedContinuation<Void, Never>] = []

    func hold() async {
        entries += 1
        guard !released else { return }
        await withCheckedContinuation { releaseWaiters.append($0) }
    }

    func waitUntilEntered() async -> Bool {
        await waitUntilEntries(1)
    }

    /// A call that never comes must fail the test, so the wait gives up at the
    /// deadline instead of suspending forever.
    func waitUntilEntries(_ target: Int, within seconds: Double = 30) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while entries < target, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return entries >= target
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

    /// A kept recording that exists lets a pass reach the injected diarizer; a
    /// missing one makes the real run skip the meeting.
    private func seedCandidate(in store: DictationStore, withRecording: Bool = false) throws {
        let start = Date(timeIntervalSince1970: 1_775_000_000)
        let recording = FileManager.default.temporaryDirectory
            .appendingPathComponent("synthetic-recording-\(UUID().uuidString).m4a")
        if withRecording {
            try Data().write(to: recording)
        }
        _ = try store.insertMeeting(
            title: "Backfill meeting",
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(80),
            rawTranscript: "[10:00:00] Speaker 1: synthetic line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recording.path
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
        try seedCandidate(in: fixture.store, withRecording: true)
        let undoGate = HoldGate()
        let diarizeGate = HoldGate()
        let model = SpeakerBackfillReviewModel(
            controller: fixture.controller,
            cancelUndo: { run, _ in
                run.cancel()
                await undoGate.hold()
            },
            diarize: { _ -> SpeakerBackfillDiarization in
                await diarizeGate.hold()
                return (segments: [], prints: [:])
            }
        )

        await model.loadCandidates()
        try #require(model.candidateCount == 1)
        try #require(model.canStart)

        model.start()
        // A pass held inside the diarizer is certainly in flight, so the cancel
        // never lands on a run that has already finished.
        let firstRun = await diarizeGate.waitUntilEntered()
        try #require(firstRun, "The first pass never reached the diarizer")

        model.cancel()
        #expect(!model.canStart)
        let undoStarted = await undoGate.waitUntilEntered()
        try #require(undoStarted, "The undo never started")
        #expect(!model.canStart)
        #expect(model.isWorking)

        model.start()
        #expect(model.phase == .idle)
        #expect(model.isWorking)

        // A refused Start leaves the diarizer alone, and a second pass would reach
        // it long before it could file a report.
        let secondRun = await diarizeGate.waitUntilEntries(2, within: 2)
        #expect(!secondRun, "A refused Start must not begin a second pass")
        let runs = await diarizeGate.entries
        #expect(runs == 1, "A refused Start must not diarize a second time")
        #expect(model.report == nil, "A refused Start must not file a report")

        await undoGate.release()
        await diarizeGate.release()
        try await waitUntilIdle(model)

        #expect(model.canStart)
        #expect(model.errorMessage == nil)
        #expect(model.phase == .idle, "The pass under the held undo reached the review")
        #expect(model.report == nil, "The pass under the held undo filed a report")
        let totalRuns = await diarizeGate.entries
        #expect(totalRuns == 1, "A refused Start must not begin a second pass")
    }

    @Test("Start comes back after an undo that fails")
    func startComesBackAfterFailedUndo() async throws {
        let fixture = try makeController()
        try seedCandidate(in: fixture.store)
        let gate = HoldGate()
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

        let undoStarted = await gate.waitUntilEntered()
        try #require(undoStarted, "The undo never started")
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
        let gate = HoldGate()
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
        let undoStarted = await gate.waitUntilEntered()
        try #require(undoStarted, "The undo never started")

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
