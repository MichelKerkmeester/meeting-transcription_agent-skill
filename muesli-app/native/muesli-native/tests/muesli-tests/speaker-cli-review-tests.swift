// ───────────────────────────────────────────────────────────────
// MODULE: Speaker CLI Review Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliCLI

@Suite("Speaker CLI review", .serialized)
struct SpeakerCLIReviewTests {
    private final class Box<T>: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: T
        init(_ value: T) { stored = value }
        var value: T {
            get { lock.lock(); defer { lock.unlock() }; return stored }
            set { lock.lock(); stored = newValue; lock.unlock() }
        }
    }

    private struct World {
        let fixture: SpeakerCLIFixture
        let supportDir: URL
        let ada: String
        let meetingID: Int64
        var context: CLIContext { CLIContext(dbPath: fixture.url.path, supportDir: supportDir.path) }
    }

    private func transcript(start: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "HH:mm:ss"
        let labels = ["Speaker 1", "Speaker 2", "Speaker 1", "Speaker 2"]
        return labels.enumerated().map { index, label in
            "[\(formatter.string(from: start.addingTimeInterval(Double(index) * 20)))] \(label): synthetic line \(index + 1)"
        }.joined(separator: "\n")
    }

    /// One kept recording with two speakers and Ada taught the first voice.
    private func world(voiceMemory: Bool = true, extraMeetings: Int = 0) throws -> World {
        let fixture = try SpeakerCLIFixture()
        let supportDir = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-review-support-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        if !voiceMemory {
            try Data(#"{"speaker_voice_memory_enabled": false}"#.utf8).write(to: supportDir.appendingPathComponent("config.json"))
        }
        let teaching = try fixture.meeting(title: "Teaching", startOffset: -86_400)
        let ada = try fixture.person(in: teaching, identifier: "contact:ada", name: "Ada Synthetic")
        try fixture.voiceprint(meetingID: teaching, label: "Speaker 1", route: .mixed, embedding: fixture.basis(0))
        try fixture.store.confirmSpeaker(meetingID: teaching, route: .mixed, label: "Speaker 1", personID: ada)
        let meetingID = try fixture.meeting(
            title: "Kept recording",
            transcript: transcript(start: fixture.meetingStart),
            recordingPath: "/tmp/synthetic-recording-1.m4a"
        )
        for index in 0..<extraMeetings {
            let offset = Double(index + 1) * 3_600
            _ = try fixture.meeting(
                title: "Kept recording \(index + 2)",
                transcript: transcript(start: fixture.meetingStart.addingTimeInterval(offset)),
                recordingPath: "/tmp/synthetic-recording-\(index + 2).m4a",
                startOffset: offset
            )
        }
        return World(fixture: fixture, supportDir: supportDir, ada: ada, meetingID: meetingID)
    }

    private func diarization(_ fixture: SpeakerCLIFixture) -> SpeakerBackfillDiarization {
        (
            segments: [
                (speakerID: "a", start: 0, end: 20), (speakerID: "b", start: 20, end: 40),
                (speakerID: "a", start: 40, end: 60), (speakerID: "b", start: 60, end: 80),
            ],
            prints: [
                "a": SpeakerPrint(embedding: fixture.basis(0), speechSeconds: 20, longestStart: 0, longestEnd: 20),
                "b": SpeakerPrint(embedding: fixture.basis(9), speechSeconds: 20, longestStart: 0, longestEnd: 20),
            ]
        )
    }

    private func environment(
        _ world: World,
        cached: Bool = true,
        lines: Box<[String]> = Box([]),
        calls: Box<Int> = Box(0)
    ) -> SpeakerReviewEnvironment {
        let fake = diarization(world.fixture)
        return SpeakerReviewEnvironment(
            modelsCached: cached,
            diarize: { _ in calls.value += 1; return fake },
            fileExists: { _ in true },
            progress: { line in lines.value += [line] }
        )
    }

    private func run(
        _ world: World,
        limit: Int? = nil,
        dryRun: Bool = false,
        allowDownload: Bool = false,
        environment env: SpeakerReviewEnvironment? = nil,
        notify: () -> Void = {},
        interrupts: SpeakerReviewInterrupts? = nil
    ) async throws -> SpeakerReviewRunPayload {
        try await SpeakerCLI.reviewRun(
            context: world.context,
            limit: limit,
            dryRun: dryRun,
            allowDownload: allowDownload,
            environment: env ?? environment(world),
            notify: notify,
            interrupts: interrupts
        )
    }

    /// The exit status a command ends with, so a test tells not_found from a database error.
    private func exitStatus(_ body: () throws -> Void) -> Int32? {
        do {
            try body()
            return nil
        } catch let error as CLIError {
            return error.exitCode
        } catch {
            return -1
        }
    }

    private func asyncExitStatus(_ body: () async throws -> Void) async -> Int32? {
        do {
            try await body()
            return nil
        } catch let error as CLIError {
            return error.exitCode
        } catch {
            return -1
        }
    }

    // MARK: run

    @Test("a review stores a suggestion from the stored voice, names nothing and reports progress per meeting")
    func runSuggestsAndNamesNothing() async throws {
        let world = try world()
        let lines = Box<[String]>([])
        let notices = Box(0)

        let payload = try await run(world, environment: environment(world, lines: lines), notify: { notices.value += 1 })

        #expect(notices.value == 1)
        #expect(payload.cancelled == false)
        #expect(payload.reviewedMeetings == [world.meetingID])
        let suggestion = try #require(payload.suggestions.first)
        #expect(suggestion.label == "Speaker 1" && suggestion.personID == world.ada && suggestion.name == "Ada Synthetic")
        #expect(suggestion.confidence == "high")
        #expect(lines.value == ["speakers review: meeting 1 of 1 (id \(world.meetingID))"])

        let shown = try SpeakerCLI.show(context: world.context, meetingID: world.meetingID)
        let label = try #require(shown.labels.first { $0.label == "Speaker 1" })
        #expect(label.personID == nil)
        #expect(label.suggestions.first?.batchID == payload.batchID)
        #expect(payload.undo == "muesli-cli speakers review undo \(try #require(payload.batchID))" + world.context.storeArguments)
    }

    @Test("a dry run counts the meetings and the audio and never diarizes or writes")
    func runDryRun() async throws {
        let world = try world(extraMeetings: 2)
        let calls = Box(0)

        let payload = try await run(world, limit: 2, dryRun: true, environment: environment(world, calls: calls))

        #expect(payload.dryRun && payload.batchID == nil)
        #expect(payload.candidateCount == 3 && payload.selectedCount == 2)
        #expect(payload.audioSeconds == 240)
        #expect(calls.value == 0)
        #expect(try world.fixture.store.speakerReviewBatches().isEmpty)
        let kept = try world.fixture.store.recentMeetings().filter { $0.title.hasPrefix("Kept recording") }
        #expect(kept.count == 3)
        for meeting in kept {
            #expect(try world.fixture.store.speakerVoiceprints(meetingID: meeting.id).isEmpty)
            #expect(try world.fixture.store.speakerAssignments(meetingID: meeting.id).isEmpty)
        }
    }

    @Test("a limit keeps the newest meetings")
    func runLimit() async throws {
        let world = try world(extraMeetings: 2)
        // A meeting added last but starting earliest holds the largest id, so newest means start time, not insertion.
        let late = try world.fixture.meeting(
            title: "Kept recording added late",
            transcript: transcript(start: world.fixture.meetingStart.addingTimeInterval(-3_600)),
            recordingPath: "/tmp/synthetic-recording-late.m4a",
            startOffset: -3_600
        )
        let newest = try #require(try world.fixture.store.recentMeetings().first { $0.title == "Kept recording 3" })
        #expect(late > newest.id)

        let payload = try await run(world, limit: 1)

        #expect(payload.reviewedMeetings == [newest.id])
    }

    @Test("a review without the speaker model stops unless a download is allowed")
    func runNeedsTheModel() async throws {
        let world = try world()
        let calls = Box(0)

        let status = await asyncExitStatus {
            _ = try await self.run(world, environment: self.environment(world, cached: false, calls: calls))
        }
        #expect(status == 3)
        #expect(calls.value == 0)
        let allowed = try await run(world, allowDownload: true, environment: environment(world, cached: false, calls: calls))
        #expect(allowed.reviewedMeetings == [world.meetingID])
    }

    @Test("a review with nothing waiting succeeds without the speaker model, and a dry run names the download flag only when it is missing")
    func runNothingWaitingNeedsNoModel() async throws {
        let world = try world()
        try world.fixture.voiceprint(meetingID: world.meetingID, route: .mixed, embedding: world.fixture.basis(2))
        let calls = Box(0)

        let payload = try await run(world, environment: environment(world, cached: false, calls: calls))

        #expect(payload.candidateCount == 0 && payload.batchID == nil && calls.value == 0)
        let waiting = try self.world()
        let dry = try await run(waiting, dryRun: true, environment: environment(waiting, cached: false))
        #expect(dry.notes.contains { $0.contains("--allow-download") })
        let allowed = try await run(waiting, dryRun: true, allowDownload: true, environment: environment(waiting, cached: false))
        #expect(!allowed.notes.contains { $0.contains("--allow-download") })
    }

    @Test("an interrupt that arrives after the last meeting still removes every row and tells the app")
    func runInterruptAfterTheWorkRemovesTheRows() async throws {
        let world = try world(extraMeetings: 1)
        let fake = diarization(world.fixture)
        let store = Box(world.fixture.store)
        let calls = Box(0)
        let storedBefore = Box(0)
        // The first meeting is read and stored as usual, so the run holds rows before the interrupt.
        // The fake of the last meeting waits out the cancel and still returns its result, so that
        // meeting's rows are written too and the run ends normally with the interrupt already raised.
        // A sleep that throws would abandon the meeting instead and never reach that path.
        let env = SpeakerReviewEnvironment(
            modelsCached: true,
            diarize: { _ in
                calls.value += 1
                guard calls.value == 2 else { return fake }
                storedBefore.value = (try? store.value.speakerReviewBatches().count) ?? 0
                kill(getpid(), SIGINT)
                for _ in 0..<1_500 where !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 20_000_000)
                }
                #expect(Task.isCancelled)
                return fake
            },
            fileExists: { _ in true },
            progress: { _ in }
        )
        let notices = Box(0)

        let payload = try await run(world, environment: env, notify: { notices.value += 1 })

        #expect(calls.value == 2)
        #expect(storedBefore.value == 1, "the run stored no row before the interrupt")
        #expect(payload.interrupted && payload.cancelled)
        #expect(payload.notes == ["The review was cancelled and every row it wrote was removed."])
        #expect(payload.batchID == nil && payload.suggestions.isEmpty)
        // An app window may have read the rows while the run went on, so the app is told they are gone.
        #expect(notices.value == 1)
        #expect(try world.fixture.store.speakerReviewBatches().isEmpty)
        for meeting in try world.fixture.store.recentMeetings() {
            #expect(try world.fixture.store.speakerVoiceprints(meetingID: meeting.id).filter { $0.batchID != nil }.isEmpty)
            #expect(try world.fixture.store.speakerAssignments(meetingID: meeting.id).filter { $0.state == .suggested }.isEmpty)
        }
    }

    @Test("an interrupt that the service did not see is settled by removing the rows, and a failed removal names the undo command and tells the app")
    func interruptSettlement() throws {
        struct Boom: Error {}
        func report(cancelled: Bool) -> SpeakerBackfillReport {
            SpeakerBackfillReport(batchID: "b1", suggestions: [], reviewedMeetingIDs: [1], skippedMeetingIDs: [], cancelled: cancelled)
        }
        let removed = Box(0)
        let notices = Box(0)
        let notify = { notices.value += 1 }

        #expect(try SpeakerCLI.settleInterruptedRun(interrupted: true, report: report(cancelled: false), batchID: "b1", undo: { removed.value += 1 }, notify: notify))
        #expect(removed.value == 1)
        #expect(try SpeakerCLI.settleInterruptedRun(interrupted: true, report: report(cancelled: true), batchID: "b1", undo: { removed.value += 1 }, notify: notify))
        #expect(try SpeakerCLI.settleInterruptedRun(interrupted: false, report: report(cancelled: false), batchID: "b1", undo: { removed.value += 1 }, notify: notify) == false)
        // The service saw the cancel and removed its own rows, so the run ends cancelled with nothing left to remove.
        #expect(try SpeakerCLI.settleInterruptedRun(interrupted: false, report: report(cancelled: true), batchID: "b1", undo: { removed.value += 1 }, notify: notify))
        #expect(removed.value == 1)
        let before = notices.value
        do {
            _ = try SpeakerCLI.settleInterruptedRun(interrupted: true, report: report(cancelled: false), batchID: "b1", undo: { throw Boom() }, notify: notify)
            Issue.record("a failed removal must throw")
        } catch let error as CLIError {
            #expect(error.exitCode == 6)
            #expect(error.errorBody.fix?.contains("speakers review undo b1") == true)
        }
        // The rows stay and an app window may have read them, so the app is told before the error leaves.
        #expect(notices.value == before + 1)
    }

    @Test("a review with voice memory off is refused")
    func runNeedsVoiceMemory() async throws {
        let world = try world(voiceMemory: false)
        let status = await asyncExitStatus { _ = try await self.run(world) }
        #expect(status == 4)
        #expect(try world.fixture.store.speakerReviewBatches().isEmpty)
    }

    @Test("an interrupt cancels the review and removes every row of the run")
    func runCancelsOnInterrupt() async throws {
        let world = try world(extraMeetings: 1)
        let first = Box(true)
        let fake = diarization(world.fixture)
        let env = SpeakerReviewEnvironment(
            modelsCached: true,
            diarize: { _ in
                if first.value {
                    first.value = false
                    return fake
                }
                kill(getpid(), SIGINT)
                // A hang guard, not a timing check: a cancel that never arrives fails the test
                // instead of stalling the suite.
                for _ in 0..<1_500 { try await Task.sleep(nanoseconds: 20_000_000) }
                Issue.record("the interrupt never cancelled the review")
                return fake
            },
            fileExists: { _ in true },
            progress: { _ in }
        )

        let payload = try await run(world, environment: env)

        #expect(payload.cancelled)
        #expect(payload.interrupted)
        #expect(payload.suggestions.isEmpty)
        #expect(try world.fixture.store.speakerReviewBatches().isEmpty)
        #expect(try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID).isEmpty)
        // The first meeting was read and suggested before the interrupt, so its suggestion must go too.
        for meeting in try world.fixture.store.recentMeetings() {
            #expect(try world.fixture.store.speakerAssignments(meetingID: meeting.id).filter { $0.state == .suggested }.isEmpty)
        }
    }

    // MARK: list, show, decide, undo

    private func reviewed(_ world: World) async throws -> String {
        let payload = try await run(world)
        return try #require(payload.batchID)
    }

    @Test("list and show read a review back from the store")
    func listAndShow() async throws {
        let world = try world()
        let batch = try await reviewed(world)

        let list = try SpeakerCLI.reviewList(context: world.context)
        #expect(list.count == 1 && list[0].batchID == batch && list[0].suggested == 1 && list[0].applied == 0)
        let shown = try SpeakerCLI.reviewShow(context: world.context, batchID: batch)
        #expect(shown.rows.count == 1)
        #expect(shown.rows[0].state == "suggested" && shown.rows[0].name == "Ada Synthetic" && shown.rows[0].meetingTitle == "Kept recording")
        #expect(exitStatus { _ = try SpeakerCLI.reviewShow(context: world.context, batchID: "no-such-batch") } == 3)
    }

    @Test("accepting a review applies each suggestion, a dry run changes nothing and the batch id stays")
    func acceptBatch() async throws {
        let world = try world()
        let batch = try await reviewed(world)

        let dry = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: true, notify: {})
        #expect(dry.dryRun && dry.items.count == 1)
        // Undo removes the whole review, so a dry run that decided nothing must not offer it.
        #expect(dry.undo == nil)
        let dryReject = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .reject, dryRun: true, notify: {})
        #expect(dryReject.items.count == 1 && dryReject.undo == nil)
        #expect(try SpeakerCLI.reviewShow(context: world.context, batchID: batch).rows[0].state == "suggested")

        let notices = Box(0)
        let done = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: { notices.value += 1 })
        #expect(done.items.count == 1 && notices.value == 1)
        #expect(done.undo == "muesli-cli speakers review undo \(batch)" + world.context.storeArguments)
        let row = try #require(try SpeakerCLI.reviewShow(context: world.context, batchID: batch).rows.first)
        #expect(row.state == "applied" && row.personID == world.ada)
        let again = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: { notices.value += 1 })
        #expect(again.items.isEmpty && notices.value == 1)
    }

    @Test("rejecting a review records a rejection so the person is not proposed again")
    func rejectBatch() async throws {
        let world = try world()
        let batch = try await reviewed(world)

        _ = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .reject, dryRun: false, notify: {})

        let shown = try SpeakerCLI.show(context: world.context, meetingID: world.meetingID)
        let label = try #require(shown.labels.first { $0.label == "Speaker 1" })
        #expect(label.rejected.map(\.personID) == [world.ada])
        #expect(label.suggestions.isEmpty)
    }

    @Test("undo removes the batch, the applied names it made and the rejections made since it began, not older ones")
    func undoBatch() async throws {
        let world = try world()
        let store = world.fixture.store
        let bob = try world.fixture.person(in: world.meetingID, identifier: "contact:bob", name: "Bob Synthetic")
        let service = SpeakerAssignmentService(store: store, settings: { SpeakerIdentitySettings() })
        try service.reject(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: bob)
        try await Task.sleep(nanoseconds: 1_300_000_000)
        let batch = try await reviewed(world)
        _ = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: {})
        try await Task.sleep(nanoseconds: 1_300_000_000)
        try service.reject(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: world.ada)

        let dry = try SpeakerCLI.reviewUndo(context: world.context, batchID: batch, dryRun: true, notify: {})
        #expect(dry.dryRun && dry.removedRejections.count == 1)
        #expect(try store.speakerReviewBatches().count == 1)

        let notices = Box(0)
        let undone = try SpeakerCLI.reviewUndo(context: world.context, batchID: batch, dryRun: false, notify: { notices.value += 1 })
        #expect(undone.removedRejections.map(\.personID) == [world.ada] && notices.value == 1)
        #expect(try store.speakerReviewBatches().isEmpty)
        #expect(try store.speakerVoiceprints(meetingID: world.meetingID).isEmpty)
        #expect(try store.speakerBatchAssignments(batchID: batch).isEmpty)
        let label = try #require(try SpeakerCLI.show(context: world.context, meetingID: world.meetingID).labels.first { $0.label == "Speaker 1" })
        #expect(label.personID == nil)
        #expect(label.rejected.map(\.personID) == [bob])
        #expect(exitStatus { _ = try SpeakerCLI.reviewUndo(context: world.context, batchID: batch, dryRun: false, notify: {}) } == 3)
    }

    @Test("accept, reject and undo of an unknown batch id are not_found")
    func unknownBatchIsNotFound() throws {
        let world = try world()
        for decision in [SpeakerReviewDecision.accept, .reject] {
            #expect(exitStatus { _ = try SpeakerCLI.reviewDecide(context: world.context, batchID: "no-such-batch", decision: decision, dryRun: false, notify: {}) } == 3)
        }
        #expect(exitStatus { _ = try SpeakerCLI.reviewUndo(context: world.context, batchID: "no-such-batch", dryRun: false, notify: {}) } == 3)
    }

    @Test("an import's mixed prints are not a review, so undo refuses its batch and leaves its rows")
    func importBatchIsNotAReview() throws {
        let world = try world()
        let store = world.fixture.store
        let importBatch = UUID().uuidString
        try world.fixture.voiceprint(meetingID: world.meetingID, label: "Speaker 1", route: .mixed, embedding: world.fixture.basis(0), batchID: importBatch)
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: world.meetingID, route: .mixed, speakerLabel: "Speaker 1", personID: world.ada,
            score: 0.9, source: .voice, state: .applied, locked: false, batchID: importBatch
        ))

        #expect(exitStatus { _ = try SpeakerCLI.reviewUndo(context: world.context, batchID: importBatch, dryRun: false, notify: {}) } == 3)
        #expect(try SpeakerCLI.reviewList(context: world.context).isEmpty)
        #expect(try store.speakerVoiceprints(meetingID: world.meetingID).map(\.batchID) == [importBatch])
        #expect(try store.speakerAssignments(meetingID: world.meetingID).map(\.personID) == [world.ada])
    }

    @Test("accepting a review skips a label named after the command read it and keeps that name")
    func acceptKeepsANameAppliedMeanwhile() async throws {
        let world = try world()
        let store = world.fixture.store
        let batch = try await reviewed(world)
        let bob = try world.fixture.person(in: world.meetingID, identifier: "contact:bob", name: "Bob Synthetic")
        try world.fixture.voiceprint(meetingID: world.meetingID, label: "Speaker 1", route: .system, embedding: world.fixture.basis(5))

        // The app names the label on its system route after the command read the batch, and the
        // review's suggestion on the mixed route still stands.
        let done = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: {}, beforeDecision: {
            do {
                try store.confirmSpeaker(meetingID: world.meetingID, route: .system, label: "Speaker 1", personID: bob)
                try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 1", personID: world.ada, score: 0.9, route: .mixed, batchID: batch)
            } catch {
                Issue.record(error)
            }
        })

        #expect(done.changed == 0)
        #expect(done.items.map(\.result) == ["skipped: the label was named meanwhile"])
        // Nothing changed, and undo would remove the whole review, so none is offered.
        #expect(done.undo == nil)
        let applied = try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 1" && $0.state == .applied }
        #expect(applied.map(\.personID) == [bob])
        let systemPrint = try #require(try store.speakerVoiceprints(meetingID: world.meetingID).first { $0.route == .system && $0.speakerLabel == "Speaker 1" })
        #expect(systemPrint.confirmed && systemPrint.personID == bob)
    }

    @Test("rejecting a review skips a label named after the command read it and keeps that name and its confirmed print")
    func rejectKeepsANameAppliedMeanwhile() async throws {
        let world = try world()
        let store = world.fixture.store
        let batch = try await reviewed(world)

        // The app confirms the suggested person on the label after the command read the batch.
        let done = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .reject, dryRun: false, notify: {}, beforeDecision: {
            do {
                try store.confirmSpeaker(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: world.ada)
            } catch {
                Issue.record(error)
            }
        })

        #expect(done.changed == 0)
        #expect(done.items.map(\.result) == ["skipped: the label was named meanwhile"])
        // Nothing changed, and undo would remove the whole review, so none is offered.
        #expect(done.undo == nil)
        let applied = try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 1" && $0.state == .applied }
        #expect(applied.map(\.personID) == [world.ada])
        let print = try #require(try store.speakerVoiceprints(meetingID: world.meetingID).first { $0.speakerLabel == "Speaker 1" })
        #expect(print.confirmed && print.personID == world.ada)
        #expect(try store.speakerRejectionRecords(meetingID: world.meetingID).isEmpty)
    }

    @Test("a review that stored no row prints no batch id and no undo")
    func runThatStoredNothingHasNoUndo() async throws {
        let world = try world()
        let fake = diarization(world.fixture)
        let env = SpeakerReviewEnvironment(modelsCached: true, diarize: { _ in fake }, fileExists: { _ in false }, progress: { _ in })
        let notices = Box(0)

        let payload = try await run(world, environment: env, notify: { notices.value += 1 })

        // Nothing was stored, so the app has nothing to read again.
        #expect(notices.value == 0)
        #expect(payload.skippedMeetings == [world.meetingID])
        #expect(payload.batchID == nil)
        #expect(payload.undo == nil)
    }

    @Test("review payloads hide a name that is an address")
    func addressNamesStayHidden() throws {
        let world = try world()
        let batch = "review-synthetic-address"
        let address = try world.fixture.person(in: world.meetingID, identifier: "contact:address", name: "synthetic@example.invalid")
        try world.fixture.voiceprint(meetingID: world.meetingID, label: "Speaker 2", route: .mixed, embedding: world.fixture.basis(3), batchID: batch)
        try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 2", personID: address, score: 0.9, route: .mixed, batchID: batch)

        let row = try #require(try SpeakerCLI.reviewShow(context: world.context, batchID: batch).rows.first { $0.label == "Speaker 2" })
        #expect(row.personID == address)
        #expect(row.name == nil)
        #expect(row.identifierOnly)
        let dry = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: true, notify: {})
        let item = try #require(dry.items.first { $0.label == "Speaker 2" })
        #expect(item.personID == address && item.name == nil)
    }

    @Test("a store that cannot be read fails every review command with a database error")
    func storeFailuresAreDatabaseErrors() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-review-broken-\(UUID().uuidString).db")
        try Data(repeating: 0x41, count: 4_096).write(to: url)
        let supportDir = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-review-broken-support-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        let context = CLIContext(dbPath: url.path, supportDir: supportDir.path)
        let env = SpeakerReviewEnvironment(modelsCached: true, diarize: { _ in throw CancellationError() }, fileExists: { _ in true }, progress: { _ in })

        let runStatus = await asyncExitStatus {
            _ = try await SpeakerCLI.reviewRun(context: context, limit: nil, dryRun: false, allowDownload: false, environment: env, notify: {})
        }
        #expect(runStatus == 6)
        let global = ["--db-path", url.path, "--support-dir", supportDir.path]
        #expect(exitStatus { try SpeakersReviewListCommand.parse(global).run() } == 6)
        #expect(exitStatus { try SpeakersReviewShowCommand.parse(["review-any"] + global).run() } == 6)
        #expect(exitStatus { try SpeakersReviewAcceptCommand.parse(["review-any"] + global).run() } == 6)
        #expect(exitStatus { try SpeakersReviewRejectCommand.parse(["review-any"] + global).run() } == 6)
        #expect(exitStatus { try SpeakersReviewUndoCommand.parse(["review-any"] + global).run() } == 6)
    }

    @Test("a raw store failure after a failed schema upgrade names the upgrade as its fix in every review command")
    func reviewCommandsBlameAFailedMigration() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-review-stale-\(UUID().uuidString).db")
        try Data(repeating: 0x41, count: 4_096).write(to: url)
        let context = CLIContext(dbPath: url.path, supportDir: url.deletingLastPathComponent().path)
        let warning = "Schema migration failed: synthetic."
        let bodies: [() throws -> Void] = [
            { _ = try SpeakerCLI.reviewList(context: context) },
            { _ = try SpeakerCLI.reviewShow(context: context, batchID: "review-any") },
            { _ = try SpeakerCLI.reviewDecide(context: context, batchID: "review-any", decision: .accept, dryRun: false, notify: {}) },
            { _ = try SpeakerCLI.reviewUndo(context: context, batchID: "review-any", dryRun: false, notify: {}) },
        ]
        for body in bodies {
            do {
                _ = try SpeakerCLI.withReviewStore(context, migrate: { _ in [warning] }, body)
                Issue.record("a store that cannot be read must fail")
            } catch let error as CLIError {
                #expect(error.errorBody.code == "database_error")
                #expect(error.errorBody.fix == warning)
            }
        }
        // A real run is handed the warnings its command computed before the run.
        let supportDir = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-review-stale-support-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        let quiet = SpeakerReviewEnvironment(modelsCached: true, diarize: { _ in (segments: [], prints: [:]) }, fileExists: { _ in true }, progress: { _ in })
        do {
            _ = try await SpeakerCLI.reviewRun(
                context: CLIContext(dbPath: url.path, supportDir: supportDir.path),
                limit: nil,
                dryRun: false,
                allowDownload: false,
                environment: quiet,
                notify: {},
                migrationWarnings: [warning]
            )
            Issue.record("a store that cannot be read must fail")
        } catch let error as CLIError {
            #expect(error.errorBody.code == "database_error")
            #expect(error.errorBody.fix == warning)
        }
    }

    @Test("the run command ignores a later interrupt until the process exits, so its result is always printed")
    func interruptsStayIgnoredUntilExit() {
        let previous = signal(SIGINT, { _ in })
        SpeakerCLI.ignoreInterruptsUntilExit()
        let current = signal(SIGINT, previous)
        #expect(unsafeBitCast(current, to: Int.self) == unsafeBitCast(SIG_IGN, to: Int.self))
    }

    @Test("an interrupted run exits 130 and any other run exits 0")
    func runExitStatus() {
        func payload(interrupted: Bool) -> SpeakerReviewRunPayload {
            SpeakerReviewRunPayload(
                dryRun: false, batchID: nil, speakerModelCached: true, candidateCount: 1, selectedCount: 1,
                audioSeconds: 0, limit: nil, reviewedMeetings: [], skippedMeetings: [], suggestions: [],
                cancelled: interrupted, interrupted: interrupted, notes: [], undo: nil, undoNote: nil
            )
        }
        #expect(SpeakerCLI.reviewExitStatus(for: payload(interrupted: true)) == 130)
        #expect(SpeakerCLI.reviewExitStatus(for: payload(interrupted: false)) == 0)
    }

    @Test("the review commands parse their arguments")
    func commandsParse() throws {
        let run = try SpeakersReviewRunCommand.parse(["--limit", "5", "--allow-download", "--dry-run"])
        #expect(run.limit == 5 && run.allowDownload && run.dryRun)
        _ = try SpeakersReviewListCommand.parse([])
        let show = try SpeakersReviewShowCommand.parse(["batch-1"])
        #expect(show.batchID == "batch-1")
        #expect(try SpeakersReviewAcceptCommand.parse(["batch-1", "--dry-run"]).dryRun)
        #expect(try SpeakersReviewRejectCommand.parse(["batch-1"]).dryRun == false)
        #expect(try SpeakersReviewUndoCommand.parse(["batch-1"]).batchID == "batch-1")
    }

    // MARK: dry runs, interrupts, printed commands

    @Test("every review dry run opens the store read-only and leaves a rollback-mode file byte for byte as it was")
    func reviewDryRunsLeaveTheFileUntouched() async throws {
        let world = try world()
        let batch = try await reviewed(world)
        let path = world.fixture.url.path
        world.fixture.execute("PRAGMA journal_mode=DELETE")
        // No connection is open now, so a shared-memory file the switch left behind is stale and safe to drop.
        try? FileManager.default.removeItem(atPath: path + "-shm")
        #expect(!FileManager.default.fileExists(atPath: path + "-wal"))
        let bytes = try Data(contentsOf: world.fixture.url)
        let global = ["--db-path", path, "--support-dir", world.supportDir.path]
        // The run command leaves SIGINT ignored, as it does until the process exits.
        let previous = signal(SIGINT, SIG_IGN)
        defer { signal(SIGINT, previous) }

        try await SpeakersReviewRunCommand.parse(["--dry-run"] + global).run()
        try SpeakersReviewAcceptCommand.parse([batch, "--dry-run"] + global).run()
        try SpeakersReviewRejectCommand.parse([batch, "--dry-run"] + global).run()
        try SpeakersReviewUndoCommand.parse([batch, "--dry-run"] + global).run()

        #expect(try Data(contentsOf: world.fixture.url) == bytes)
        #expect(!FileManager.default.fileExists(atPath: path + "-wal"))
        #expect(!FileManager.default.fileExists(atPath: path + "-shm"))
    }

    @Test("a review dry run on a store without the speaker tables says a dry run does not upgrade the schema")
    func reviewDryRunOnAStaleStoreNamesTheSchema() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-review-bare-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("muesli.db")
        var handle: OpaquePointer?
        #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
        sqlite3_close(handle)
        let global = ["--db-path", url.path, "--support-dir", directory.path]
        let hint = "A dry run does not upgrade the schema"

        func expectHint(_ error: Error?) {
            let error = error as? CLIError
            #expect(error?.exitCode == 6, "expected a database error, got \(String(describing: error))")
            #expect(error?.errorBody.fix?.contains(hint) == true, "no schema hint in \(String(describing: error))")
        }
        for body in [
            { try SpeakersReviewAcceptCommand.parse(["review-any", "--dry-run"] + global).run() },
            { try SpeakersReviewRejectCommand.parse(["review-any", "--dry-run"] + global).run() },
            { try SpeakersReviewUndoCommand.parse(["review-any", "--dry-run"] + global).run() },
        ] as [() throws -> Void] {
            do { try body(); Issue.record("a dry run on a store without tables must fail") } catch { expectHint(error) }
        }
        let quiet = SpeakerReviewEnvironment(
            modelsCached: true,
            diarize: { _ in (segments: [], prints: [:]) },
            fileExists: { _ in true },
            progress: { _ in }
        )
        let context = CLIContext(dbPath: url.path, supportDir: directory.path)
        do {
            _ = try await SpeakerCLI.reviewRun(context: context, limit: nil, dryRun: true, allowDownload: false, environment: quiet, notify: {})
            Issue.record("a dry run on a store without tables must fail")
        } catch { expectHint(error) }

        func storeError(_ code: Int) -> Error {
            NSError(domain: "MeetingChatDB", code: code, userInfo: [NSLocalizedDescriptionKey: "Meeting chat storage could not be updated."])
        }
        #expect(SpeakerCLI.dryRunFix(for: storeError(1)) != nil)
        #expect(SpeakerCLI.dryRunFix(for: storeError(5)) == nil, "a busy store is not a stale schema")
        #expect(SpeakerCLI.dryRunFix(for: storeError(26)) == nil, "a broken file is not a stale schema")
    }

    @Test("an interrupt that arrives before the review starts its work cancels it, exits 130 and writes nothing")
    func runInterruptBeforeTheWorkWritesNothing() async throws {
        let world = try world()
        let calls = Box(0)
        let interrupts = SpeakerReviewInterrupts()
        let previous = signal(SIGINT, SIG_IGN)
        defer {
            interrupts.stop()
            signal(SIGINT, previous)
        }
        kill(getpid(), SIGINT)
        // A hang guard, not a timing check: the watcher reports the signal on a queue of its own.
        for _ in 0..<1_500 where !interrupts.isRaised { try await Task.sleep(nanoseconds: 20_000_000) }
        #expect(interrupts.isRaised)
        let notices = Box(0)

        let payload = try await SpeakerCLI.reviewRun(
            context: world.context,
            limit: nil,
            dryRun: false,
            allowDownload: false,
            environment: environment(world, calls: calls),
            notify: { notices.value += 1 },
            interrupts: interrupts
        )

        #expect(payload.cancelled && payload.interrupted)
        #expect(payload.notes == ["The review was cancelled before it wrote anything."])
        // The run wrote nothing, so the app has nothing to read again.
        #expect(notices.value == 0)
        #expect(SpeakerCLI.reviewExitStatus(for: payload) == 130)
        #expect(payload.batchID == nil && payload.undo == nil && payload.suggestions.isEmpty)
        #expect(calls.value == 0)
        #expect(try world.fixture.store.speakerReviewBatches().isEmpty)
        #expect(try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID).isEmpty)
    }

    @Test("the run command leaves SIGINT ignored when it returns, so a Ctrl-C before the exit cannot kill it")
    func runCommandLeavesInterruptsIgnored() async throws {
        let world = try world()
        let previous = signal(SIGINT, { _ in })
        defer { signal(SIGINT, previous) }

        try await SpeakersReviewRunCommand.parse([
            "--dry-run", "--db-path", world.fixture.url.path, "--support-dir", world.supportDir.path,
        ]).run()

        let current = signal(SIGINT, { _ in })
        #expect(unsafeBitCast(current, to: Int.self) == unsafeBitCast(SIG_IGN, to: Int.self))
    }

    @Test("review payloads print a missing batch id and undo as null and say in a sentence why there is no undo")
    func reviewPayloadsPrintAMissingUndoAsNull() async throws {
        func object(_ value: some Encodable) throws -> [String: Any] {
            try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(value)) as? [String: Any])
        }
        func note(_ json: [String: Any]) -> String { json["undoNote"] as? String ?? "" }
        let world = try world()

        let dryRun = try object(try await run(world, dryRun: true))
        #expect(dryRun["batchID"] is NSNull && dryRun["undo"] is NSNull)
        #expect(note(dryRun).contains("dry run"))

        let stored = try await run(world)
        let batch = try #require(stored.batchID)
        let storedJSON = try object(stored)
        #expect(storedJSON["batchID"] as? String == batch && storedJSON["undo"] is String)
        #expect(storedJSON["undoNote"] is NSNull)

        let dryDecision = try object(try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: true, notify: {}))
        #expect(dryDecision["undo"] is NSNull && note(dryDecision).contains("dry run"))
        let decision = try object(try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: {}))
        #expect(decision["undo"] is String && decision["undoNote"] is NSNull)
        let nothing = try object(try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: {}))
        #expect(nothing["undo"] is NSNull && note(nothing).contains("Nothing changed"))

        let empty = try self.world()
        let fake = diarization(empty.fixture)
        let unread = SpeakerReviewEnvironment(modelsCached: true, diarize: { _ in fake }, fileExists: { _ in false }, progress: { _ in })
        let none = try object(try await run(empty, environment: unread))
        #expect(none["batchID"] is NSNull && none["undo"] is NSNull)
        #expect(note(none).contains("no row"))
    }

    @Test("a printed undo names the store the caller gave, so running it reaches the same store")
    func printedUndoReachesTheSameStore() async throws {
        let world = try world()
        let path = world.fixture.url.path
        func parsed(_ command: String) throws -> SpeakersReviewUndoCommand {
            let words = SpeakerCLIFixture.shellWords(command)
            #expect(Array(words.prefix(4)) == ["muesli-cli", "speakers", "review", "undo"])
            return try SpeakersReviewUndoCommand.parse(Array(words.dropFirst(4)))
        }

        let first = try await run(world)
        let batch = try #require(first.batchID)
        let fromRun = try parsed(try #require(first.undo))
        #expect(fromRun.batchID == batch && fromRun.global.dbPath == path && fromRun.global.supportDir == world.supportDir.path)

        let onlyPath = CLIContext(dbPath: path, supportDir: nil)
        let done = try SpeakerCLI.reviewDecide(context: onlyPath, batchID: batch, decision: .accept, dryRun: false, notify: {})
        let undo = try #require(done.undo)
        #expect(undo.contains("--db-path \(SpeakerCLI.shellQuoted(path))"))
        let fromDecide = try parsed(undo)
        #expect(fromDecide.batchID == batch && fromDecide.global.dbPath == path && fromDecide.global.supportDir == nil)
    }

    // MARK: decisions that race the app

    @Test("a store failure partway through a decision is a database error that counts the rows decided, names show and undo, and still tells the app")
    func decideFailurePartwayStillNotifies() async throws {
        // One or two decisions land before the failure, so the message is read in the singular and the plural.
        for decision in [SpeakerReviewDecision.accept, .reject] {
            for landed in [1, 2] {
                let world = try world(extraMeetings: landed - 1)
                let store = world.fixture.store
                let batch = try await reviewed(world)
                let bob = try world.fixture.person(in: world.meetingID, identifier: "contact:bob", name: "Bob Synthetic")
                try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 2", personID: bob, score: 0.9, route: .mixed, batchID: batch)
                let label = "\(decision.rawValue) after \(landed)"
                #expect(try store.speakerBatchAssignments(batchID: batch).filter { $0.state == .suggested }.count == landed + 1, "\(label)")
                // An accept writes the dropped names and a reject writes a rejection, so the decision after
                // the landed ones meets the table it needs gone: a store failure, not a refusal.
                let table = decision == .accept ? "meeting_speaker_dropped_names" : "meeting_speaker_rejections"
                let decisions = Box(0)
                let notices = Box(0)

                var failure: CLIError?
                do {
                    _ = try SpeakerCLI.withReviewStore(world.context) {
                        try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: decision, dryRun: false, notify: { notices.value += 1 }, beforeDecision: {
                            decisions.value += 1
                            if decisions.value == landed + 1 { world.fixture.execute("DROP TABLE \(table)") }
                        })
                    }
                    Issue.record("a store failure must end the decision: \(label)")
                } catch let error as CLIError {
                    failure = error
                }

                let error = try #require(failure)
                #expect(error.exitCode == 6, "\(label)")
                let done = decision == .accept ? "accepted" : "rejected"
                let counted = landed == 1 ? "1 suggestion was \(done)" : "\(landed) suggestions were \(done)"
                #expect(error.errorBody.message.hasPrefix("\(counted) before a store failure stopped the rest"), "\(label): \(error.errorBody.message)")
                let fix = try #require(error.errorBody.fix)
                #expect(fix.contains("muesli-cli speakers review show \(batch)\(world.context.storeArguments)"), "\(label): \(fix)")
                #expect(fix.contains("muesli-cli speakers review undo \(batch)\(world.context.storeArguments)"), "\(label): \(fix)")
                #expect(decisions.value == landed + 1, "\(label)")
                #expect(notices.value == 1, "\(label)")
                // The decisions that landed stay, and the one the failure stopped is still a suggestion.
                let rows = try store.speakerBatchAssignments(batchID: batch)
                #expect(rows.filter { $0.state == .suggested }.count == 1, "\(label)")
                if decision == .accept {
                    #expect(rows.filter { $0.state == .applied }.count == landed, "\(label)")
                } else {
                    #expect(rows.count == 1, "\(label)")
                }
                if decision == .accept && landed == 1 {
                    let applied = try store.speakerAssignments(meetingID: world.meetingID).filter { $0.state == .applied }
                    #expect(applied.map(\.speakerLabel) == ["Speaker 1"] && applied.map(\.personID) == [world.ada])
                }
            }
        }
    }

    @Test("a store failure on the first decision leaves as the store's own error, claims no count and tells the app nothing")
    func decideFailureOnTheFirstRowClaimsNoCount() async throws {
        for decision in [SpeakerReviewDecision.accept, .reject] {
            let world = try world()
            let store = world.fixture.store
            let batch = try await reviewed(world)
            let table = decision == .accept ? "meeting_speaker_dropped_names" : "meeting_speaker_rejections"
            let decisions = Box(0)
            let notices = Box(0)

            var failure: Error?
            do {
                _ = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: decision, dryRun: false, notify: { notices.value += 1 }, beforeDecision: {
                    decisions.value += 1
                    if decisions.value == 1 { world.fixture.execute("DROP TABLE \(table)") }
                })
                Issue.record("a store failure must end the decision: \(decision)")
            } catch {
                failure = error
            }

            // Nothing was decided, so there is no count to report and nothing to undo: the failure is the
            // store's own, for the command to map as any other store failure.
            let error = try #require(failure)
            #expect(!(error is CLIError), "\(decision): \(error)")
            #expect(decisions.value == 1, "\(decision)")
            #expect(notices.value == 0, "\(decision)")
            #expect(try store.speakerBatchAssignments(batchID: batch).filter { $0.state == .suggested }.count == 1, "\(decision)")

            // Mapped as the command maps it, the message still claims no decision. The command's schema
            // upgrade may make the table again, so it goes again before the first decision.
            var mapped: CLIError?
            do {
                _ = try SpeakerCLI.withReviewStore(world.context) {
                    try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: decision, dryRun: false, notify: { notices.value += 1 }, beforeDecision: {
                        world.fixture.execute("DROP TABLE IF EXISTS \(table)")
                    })
                }
                Issue.record("the decision must still fail on the missing table: \(decision)")
            } catch let error as CLIError {
                mapped = error
            }
            let message = try #require(mapped).errorBody.message
            #expect(mapped?.exitCode == 6, "\(decision)")
            #expect(!message.contains("before a store failure stopped the rest"), "\(decision): \(message)")
            #expect(!message.contains("0 suggestions were"), "\(decision): \(message)")
            #expect(notices.value == 0, "\(decision)")
        }
    }

    @Test("a confirm that requires the suggestion fails once the suggestion was rejected, and the rejection stays")
    func confirmRequiringTheSuggestionKeepsARejection() async throws {
        let world = try world()
        let store = world.fixture.store
        _ = try await reviewed(world)
        try store.rejectSpeaker(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: world.ada)

        #expect(throws: SpeakerAssignmentError.noSuggestion) {
            try store.confirmSpeaker(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: world.ada, requiringSuggestion: true)
        }

        #expect(try store.speakerRejectionRecords(meetingID: world.meetingID).map(\.personID) == [world.ada])
        #expect(try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 1" }.isEmpty)
    }

    @Test("an accept that waits for the write lock while another process rejects the suggestion keeps that rejection")
    func acceptWaitingForTheLockKeepsARejection() async throws {
        let world = try world()
        let store = world.fixture.store
        _ = try await reviewed(world)
        let service = Box(SpeakerAssignmentService(store: store, settings: { SpeakerIdentitySettings() }))
        let meetingID = world.meetingID
        let ada = world.ada
        var holder: OpaquePointer?
        defer { sqlite3_close(holder) }
        #expect(sqlite3_open(world.fixture.url.path, &holder) == SQLITE_OK)
        #expect(sqlite3_exec(holder, "BEGIN IMMEDIATE", nil, nil, nil) == SQLITE_OK)
        let outcome = Box<Error?>(nil)
        let finished = Box(false)

        Thread.detachNewThread {
            do {
                try service.value.accept(meetingID: meetingID, route: .mixed, label: "Speaker 1", personID: ada)
            } catch {
                outcome.value = error
            }
            finished.value = true
        }
        // The accept reads the suggestion at once and then waits for the lock held here. Should it
        // read only after the commit below, it finds no suggestion and the outcome is the same.
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let rejectAndCommit = """
            INSERT INTO meeting_speaker_rejections (meeting_id, route, speaker_label, person_id, created_at)
            VALUES (\(meetingID), 'mixed', 'Speaker 1', '\(ada)', \(Date().timeIntervalSince1970));
            DELETE FROM meeting_speaker_assignments WHERE meeting_id = \(meetingID) AND speaker_label = 'Speaker 1' AND person_id = '\(ada)';
            COMMIT;
            """
        #expect(sqlite3_exec(holder, rejectAndCommit, nil, nil, nil) == SQLITE_OK)
        // A hang guard, not a timing check.
        for _ in 0..<1_500 where !finished.value { try await Task.sleep(nanoseconds: 20_000_000) }

        #expect(finished.value)
        #expect(outcome.value as? SpeakerAssignmentError == .noSuggestion)
        #expect(try store.speakerRejectionRecords(meetingID: meetingID).map(\.personID) == [ada])
        #expect(try store.speakerAssignments(meetingID: meetingID).filter { $0.speakerLabel == "Speaker 1" && $0.state == .applied }.isEmpty)
    }

    @Test("rejecting a review skips a label whose automatic name of the same person the operator confirmed after the command read it")
    func rejectKeepsAConfirmationOfTheSamePersonMadeMeanwhile() async throws {
        let world = try world()
        let store = world.fixture.store
        let batch = try await reviewed(world)
        // Ada already holds the label by voice on the system route, beside the review's suggestion on the mixed route.
        try world.fixture.voiceprint(meetingID: world.meetingID, label: "Speaker 1", route: .system, embedding: world.fixture.basis(0))
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: world.meetingID, route: .system, speakerLabel: "Speaker 1", personID: world.ada,
            score: 0.95, source: .voice, state: .applied, locked: false, batchID: nil
        ))

        let done = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .reject, dryRun: false, notify: {}, beforeDecision: {
            do {
                try store.confirmSpeaker(meetingID: world.meetingID, route: .system, label: "Speaker 1", personID: world.ada)
            } catch {
                Issue.record(error)
            }
        })

        #expect(done.changed == 0)
        #expect(done.items.map(\.result) == ["skipped: the label was named meanwhile"])
        let applied = try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 1" && $0.state == .applied }
        #expect(applied.map(\.personID) == [world.ada])
        #expect(applied.first?.source == .user && applied.first?.locked == true)
        let systemPrint = try #require(try store.speakerVoiceprints(meetingID: world.meetingID).first { $0.route == .system && $0.speakerLabel == "Speaker 1" })
        #expect(systemPrint.confirmed && systemPrint.personID == world.ada)
        #expect(try store.speakerRejectionRecords(meetingID: world.meetingID).isEmpty)
    }

    @Test("accepting a review skips a suggestion the app already accepted after the command read it, and offers no undo")
    func acceptSkipsASuggestionAcceptedMeanwhile() async throws {
        let world = try world()
        let store = world.fixture.store
        let batch = try await reviewed(world)
        let app = SpeakerAssignmentService(store: store, settings: { SpeakerIdentitySettings() })
        let notices = Box(0)

        let done = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: { notices.value += 1 }, beforeDecision: {
            do {
                try app.accept(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: world.ada)
            } catch {
                Issue.record(error)
            }
        })

        #expect(done.changed == 0)
        #expect(done.items.map(\.result) == ["skipped: already named"])
        #expect(done.undo == nil)
        #expect(notices.value == 0)
        let applied = try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 1" && $0.state == .applied }
        #expect(applied.map(\.personID) == [world.ada])
    }

    @Test("accepting a review skips a suggestion the app rejected after the command read it, keeps the rejection and does not count it")
    func acceptSkipsASuggestionRejectedMeanwhile() async throws {
        let world = try world()
        let store = world.fixture.store
        let batch = try await reviewed(world)
        let notices = Box(0)

        let done = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: { notices.value += 1 }, beforeDecision: {
            do {
                try store.rejectSpeaker(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: world.ada)
            } catch {
                Issue.record(error)
            }
        })

        #expect(done.changed == 0)
        #expect(done.items.map(\.result) == ["skipped: the suggestion changed"])
        #expect(done.undo == nil)
        #expect(notices.value == 0)
        #expect(try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 1" && $0.state == .applied }.isEmpty)
        #expect(try store.speakerRejectionRecords(meetingID: world.meetingID).map(\.personID) == [world.ada])
    }

    @Test("a dry run counts the audio of the recordings that still exist only")
    func runDryRunCountsOnlyExistingRecordings() async throws {
        let world = try world(extraMeetings: 1)
        let fake = diarization(world.fixture)
        let env = SpeakerReviewEnvironment(
            modelsCached: true,
            diarize: { _ in fake },
            fileExists: { $0.path != "/tmp/synthetic-recording-2.m4a" },
            progress: { _ in }
        )

        let payload = try await run(world, dryRun: true, environment: env)

        #expect(payload.candidateCount == 2 && payload.selectedCount == 2)
        #expect(payload.audioSeconds == 120)
    }

    @Test("a dry run counts only the audio a real run reads, leaving out a kept recording whose transcript has no timed line or whose start cannot be read")
    func runDryRunCountsOnlyWhatTheRunReads() async throws {
        let world = try world(extraMeetings: 2)
        let kept = try world.fixture.store.recentMeetings()
        let untimed = try #require(kept.first { $0.title == "Kept recording 2" }).id
        let undated = try #require(kept.first { $0.title == "Kept recording 3" }).id
        world.fixture.execute("UPDATE meetings SET raw_transcript = 'Speaker 1: synthetic line without a time' WHERE id = \(untimed)")
        world.fixture.execute("UPDATE meetings SET start_time = 'not a date' WHERE id = \(undated)")

        let dry = try await run(world, dryRun: true)

        #expect(dry.candidateCount == 3 && dry.selectedCount == 3)
        #expect(dry.audioSeconds == 120)

        let real = try await run(world)

        #expect(real.reviewedMeetings == [world.meetingID])
        #expect(Set(real.skippedMeetings) == [untimed, undated] && real.skippedMeetings.count == 2)
    }

    @Test("a review run and an undo dry run hide a name that is an address")
    func addressNamesStayHiddenInRunAndUndo() async throws {
        let world = try world()
        let store = world.fixture.store
        // The second voice of the kept recording belongs to a person known only by an address.
        let teaching = try world.fixture.meeting(title: "Teaching address", startOffset: -172_800)
        let address = try world.fixture.person(in: teaching, identifier: "contact:address", name: "synthetic@example.invalid")
        try world.fixture.voiceprint(meetingID: teaching, label: "Speaker 1", route: .mixed, embedding: world.fixture.basis(9))
        try store.confirmSpeaker(meetingID: teaching, route: .mixed, label: "Speaker 1", personID: address)

        let payload = try await run(world)
        let batch = try #require(payload.batchID)
        let suggestion = try #require(payload.suggestions.first { $0.personID == address })
        #expect(suggestion.name == nil && suggestion.identifierOnly)

        let service = SpeakerAssignmentService(store: store, settings: { SpeakerIdentitySettings() })
        try service.reject(meetingID: world.meetingID, route: .mixed, label: suggestion.label, personID: address)
        let undo = try SpeakerCLI.reviewUndo(context: world.context, batchID: batch, dryRun: true, notify: {})
        let removed = try #require(undo.removedRejections.first { $0.personID == address })
        #expect(removed.name == nil)
    }

    // MARK: rejections that race the app, runs that fail

    @Test("a reject that requires the suggestion fails once the suggestion was accepted, and the accepted name stays")
    func rejectRequiringTheSuggestionKeepsAnAcceptedName() async throws {
        let world = try world()
        let store = world.fixture.store
        _ = try await reviewed(world)
        try store.confirmSpeaker(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: world.ada, requiringSuggestion: true)
        // The expectation matches the accepted name, so only the suggestion check can stop the reject.
        let expectation = SpeakerNameExpectation(appliedPersonID: world.ada, appliedSource: .user, appliedLocked: true)

        #expect(throws: SpeakerAssignmentError.noSuggestion) {
            try store.rejectSpeaker(meetingID: world.meetingID, route: .mixed, label: "Speaker 1", personID: world.ada, expecting: expectation, requiringSuggestion: true)
        }

        let applied = try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 1" && $0.state == .applied }
        #expect(applied.map(\.personID) == [world.ada])
        #expect(try store.speakerRejectionRecords(meetingID: world.meetingID).isEmpty)
        let print = try #require(try store.speakerVoiceprints(meetingID: world.meetingID).first { $0.speakerLabel == "Speaker 1" })
        #expect(print.confirmed && print.personID == world.ada)
    }

    @Test("rejecting a review skips a suggestion the app accepted or rejected before the command read its label, keeps that decision and does not count it")
    func rejectSkipsASuggestionDecidedBeforeItsLabelWasRead() async throws {
        for appRejects in [false, true] {
            let world = try world()
            let store = world.fixture.store
            let batch = try await reviewed(world)
            let bob = try world.fixture.person(in: world.meetingID, identifier: "contact:bob", name: "Bob Synthetic")
            try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 2", personID: bob, score: 0.9, route: .mixed, batchID: batch)
            let app = SpeakerAssignmentService(store: store, settings: { SpeakerIdentitySettings() })
            let decisions = Box(0)

            // The hook runs once the command read the first label, so the app decides the second
            // suggestion after the command read the batch and before it reads that label.
            let done = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .reject, dryRun: false, notify: {}, beforeDecision: {
                decisions.value += 1
                guard decisions.value == 1 else { return }
                do {
                    if appRejects {
                        try app.reject(meetingID: world.meetingID, route: .mixed, label: "Speaker 2", personID: bob)
                    } else {
                        try app.accept(meetingID: world.meetingID, route: .mixed, label: "Speaker 2", personID: bob)
                    }
                } catch {
                    Issue.record(error)
                }
            })

            #expect(done.changed == 1, "app rejects: \(appRejects)")
            #expect(done.items.map(\.result) == ["rejected", "skipped: the suggestion changed"], "app rejects: \(appRejects)")
            let second = try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 2" }
            let rejections = try store.speakerRejectionRecords(meetingID: world.meetingID).filter { $0.speakerLabel == "Speaker 2" }
            if appRejects {
                #expect(second.isEmpty)
                #expect(rejections.map(\.personID) == [bob])
            } else {
                #expect(second.map(\.personID) == [bob] && second.first?.state == .applied)
                #expect(second.first?.source == .user && second.first?.locked == true)
                #expect(rejections.isEmpty)
                let print = try #require(try store.speakerVoiceprints(meetingID: world.meetingID).first { $0.speakerLabel == "Speaker 2" })
                #expect(print.confirmed && print.personID == bob)
            }
        }
    }

    @Test("a decision dry run reports the items and the count a real run makes on the same store, also where the person already holds the label on another route")
    func decideDryRunMatchesTheRealRun() async throws {
        for decision in [SpeakerReviewDecision.accept, .reject] {
            let world = try world()
            let store = world.fixture.store
            let batch = try await reviewed(world)
            let bob = try world.fixture.person(in: world.meetingID, identifier: "contact:bob", name: "Bob Synthetic")
            try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 2", personID: bob, score: 0.9, route: .mixed, batchID: batch)
            // Ada already holds the first label by voice on the system route, beside the review's suggestion of her on the mixed route.
            try store.upsertSpeakerAssignment(SpeakerAssignment(
                meetingID: world.meetingID, route: .system, speakerLabel: "Speaker 1", personID: world.ada,
                score: 0.95, source: .voice, state: .applied, locked: false, batchID: nil
            ))

            let dry = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: decision, dryRun: true, notify: {})
            let real = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: decision, dryRun: false, notify: {})

            let done = decision == .accept ? "accepted" : "rejected"
            #expect(dry.items.map(\.label) == real.items.map(\.label), "\(decision)")
            #expect(dry.items.map { $0.result.replacingOccurrences(of: "would \(decision.rawValue)", with: done) } == real.items.map(\.result), "\(decision)")
            #expect(dry.changed == real.changed, "\(decision)")
        }
    }

    /// Runs a review of two meetings whose store changes under it while the second one is read. With
    /// `interrupts`, a Ctrl-C raises that watcher in the same read, so the change hits an interrupted run.
    private func runChangingTheSecondMeeting(
        _ sql: String,
        interrupts: SpeakerReviewInterrupts? = nil
    ) async throws -> (world: World, result: Result<SpeakerReviewRunPayload, CLIError>, notices: Int) {
        let world = try world(extraMeetings: 1)
        let fake = diarization(world.fixture)
        let url = world.fixture.url
        let calls = Box(0)
        let env = SpeakerReviewEnvironment(
            modelsCached: true,
            diarize: { _ in
                calls.value += 1
                guard calls.value == 2 else { return fake }
                SpeakerCLIFixture.execute(sql, at: url)
                if let interrupts {
                    kill(getpid(), SIGINT)
                    // A hang guard, not a timing check: the watcher reports the signal on a queue of its own.
                    // A sleep that throws would abandon the meeting instead of reaching the store failure.
                    for _ in 0..<1_500 where !interrupts.isRaised {
                        try? await Task.sleep(nanoseconds: 20_000_000)
                    }
                    #expect(interrupts.isRaised)
                }
                return fake
            },
            fileExists: { _ in true },
            progress: { _ in }
        )
        let notices = Box(0)
        do {
            let payload = try await run(world, environment: env, notify: { notices.value += 1 }, interrupts: interrupts)
            return (world, .success(payload), notices.value)
        } catch let error as CLIError {
            return (world, .failure(error), notices.value)
        }
    }

    private func runFailingOnTheSecondMeeting(_ sql: String) async throws -> (world: World, error: CLIError, notices: Int) {
        let changed = try await runChangingTheSecondMeeting(sql)
        guard case .failure(let error) = changed.result else {
            throw CLIError.invalidInput("the review was expected to fail")
        }
        return (changed.world, error, changed.notices)
    }

    @Test("an interrupted review whose store failure still removed every row ends cancelled and exits 130, and one whose rows remain names the undo")
    func runInterruptedStoreFailure() async throws {
        let previous = signal(SIGINT, SIG_IGN)
        defer { signal(SIGINT, previous) }
        func interrupted(_ sql: String) async throws -> (world: World, result: Result<SpeakerReviewRunPayload, CLIError>, notices: Int) {
            let interrupts = SpeakerReviewInterrupts()
            defer { interrupts.stop() }
            return try await runChangingTheSecondMeeting(sql, interrupts: interrupts)
        }

        // The run fails after the Ctrl-C and its own removal works, so nothing was kept and the
        // operator stopped it: the cancelled payload, not a store fault.
        let gone = try await interrupted("DROP TABLE meeting_speaker_rejections")
        switch gone.result {
        case .success(let payload):
            #expect(payload.cancelled && payload.interrupted)
            #expect(payload.notes == ["The review was cancelled and every row it wrote was removed."])
            #expect(payload.batchID == nil && payload.undo == nil && payload.suggestions.isEmpty)
            #expect(SpeakerCLI.reviewExitStatus(for: payload) == 130)
        case .failure(let error):
            Issue.record("an interrupted review that kept no row must end cancelled: \(error.errorBody.message)")
        }
        #expect(gone.notices == 1)
        #expect(try gone.world.fixture.store.speakerReviewBatches().isEmpty)
        for meeting in try gone.world.fixture.store.recentMeetings() {
            #expect(try gone.world.fixture.store.speakerAssignments(meetingID: meeting.id).filter { $0.state == .suggested }.isEmpty)
        }

        // The removal fails too, so the rows stay and the error names the undo even after a Ctrl-C.
        let kept = try await interrupted("DROP TABLE meeting_speaker_rejections; DROP TABLE meeting_people_merge_speaker_rows")
        let batch = try #require(try kept.world.fixture.store.speakerReviewBatches().first?.batchID)
        switch kept.result {
        case .success:
            Issue.record("an interrupted review that kept its rows must fail and name the undo")
        case .failure(let error):
            #expect(error.exitCode == 6)
            #expect(error.errorBody.message.contains("could not be removed"), "\(error.errorBody.message)")
            #expect(error.errorBody.fix == "Run `muesli-cli speakers review undo \(batch)\(kept.world.context.storeArguments)`.")
        }
        #expect(kept.notices == 1)
    }

    @Test("a review that stops on a store failure says whether its rows are gone, names the undo when they may remain, and tells the app either way")
    func runStoreFailureSaysWhatItLeft() async throws {
        // The run fails and its own removal works, so nothing is left.
        let gone = try await runFailingOnTheSecondMeeting("DROP TABLE meeting_speaker_rejections")
        #expect(gone.error.exitCode == 6)
        #expect(gone.error.errorBody.fix == nil)
        #expect(gone.error.errorBody.message.contains("left no row behind"), "\(gone.error.errorBody.message)")
        #expect(!gone.error.errorBody.message.contains("could not be removed"), "\(gone.error.errorBody.message)")
        #expect(try gone.world.fixture.store.speakerReviewBatches().isEmpty)
        // The first meeting's rows were stored and an app window may have read them, so the app reads again.
        #expect(gone.notices == 1)

        // The run fails and its removal fails too, so the rows of the first meeting stay.
        let kept = try await runFailingOnTheSecondMeeting("DROP TABLE meeting_speaker_rejections; DROP TABLE meeting_people_merge_speaker_rows")
        let batch = try #require(try kept.world.fixture.store.speakerReviewBatches().first?.batchID)
        #expect(kept.error.exitCode == 6)
        #expect(kept.error.errorBody.message.contains("could not be removed"), "\(kept.error.errorBody.message)")
        #expect(kept.error.errorBody.fix == "Run `muesli-cli speakers review undo \(batch)\(kept.world.context.storeArguments)`.")
        #expect(kept.notices == 1)

        // The check itself cannot read the store, so the rows may remain and the undo is named.
        let unknown = try await runFailingOnTheSecondMeeting("DROP TABLE meeting_speaker_voiceprints")
        #expect(unknown.error.exitCode == 6)
        #expect(unknown.error.errorBody.message.contains("whether its rows were removed could not be checked"), "\(unknown.error.errorBody.message)")
        #expect(!unknown.error.errorBody.message.contains("could not be removed"), "\(unknown.error.errorBody.message)")
        #expect(!unknown.error.errorBody.message.contains("left no row behind"), "\(unknown.error.errorBody.message)")
        let fix = try #require(unknown.error.errorBody.fix)
        #expect(fix.hasPrefix("Run `muesli-cli speakers review undo \(SpeakerBackfillService.reviewBatchPrefix)"), "\(fix)")
        #expect(fix.hasSuffix("\(unknown.world.context.storeArguments)`."), "\(fix)")
        #expect(unknown.notices == 1)
    }

    @Test("a review that stored its rows and then cannot read the names still tells the app and names the batch, show and undo")
    func runThatCannotReadNamesAfterStoringNamesTheBatch() async throws {
        let world = try world()
        let fake = diarization(world.fixture)
        let url = world.fixture.url
        let env = SpeakerReviewEnvironment(
            modelsCached: true,
            diarize: { _ in
                // The meeting's rows are stored after this, and the names read after the run finds no name column.
                SpeakerCLIFixture.execute("ALTER TABLE meeting_people RENAME COLUMN display_name TO synthetic_name", at: url)
                return fake
            },
            fileExists: { _ in true },
            progress: { _ in }
        )
        let notices = Box(0)

        var failure: CLIError?
        do {
            _ = try await run(world, environment: env, notify: { notices.value += 1 })
            Issue.record("a names read that fails must fail the run")
        } catch let error as CLIError {
            failure = error
        }

        let error = try #require(failure)
        let batch = try #require(try world.fixture.store.speakerReviewBatches().first?.batchID)
        #expect(notices.value == 1)
        #expect(error.exitCode == 6)
        let fix = try #require(error.errorBody.fix)
        #expect(fix.contains("muesli-cli speakers review show \(batch)\(world.context.storeArguments)"), "\(fix)")
        #expect(fix.contains("muesli-cli speakers review undo \(batch)\(world.context.storeArguments)"), "\(fix)")
    }

    @Test("a review that stored nothing and then cannot read the names fails as a store failure and names no batch")
    func runThatStoredNothingAndCannotReadNamesNamesNoBatch() async throws {
        let world = try world()
        let fake = diarization(world.fixture)
        let url = world.fixture.url
        let renamed = Box(false)
        let env = SpeakerReviewEnvironment(
            modelsCached: true,
            diarize: { _ in fake },
            // The recording is gone, so the meeting is skipped and no row is stored.
            fileExists: { _ in false },
            // The progress line comes after the run read the people it matches against, so the names
            // read after the run is the first read that finds no name column.
            progress: { _ in
                guard !renamed.value else { return }
                renamed.value = true
                SpeakerCLIFixture.execute("ALTER TABLE meeting_people RENAME COLUMN display_name TO synthetic_name", at: url)
            }
        )
        let notices = Box(0)

        var failure: CLIError?
        do {
            _ = try await run(world, environment: env, notify: { notices.value += 1 })
            Issue.record("a names read that fails must fail the run")
        } catch let error as CLIError {
            failure = error
        }

        let error = try #require(failure)
        #expect(renamed.value)
        #expect(try world.fixture.store.speakerReviewBatches().isEmpty)
        #expect(notices.value == 0)
        #expect(error.exitCode == 6)
        // No batch was stored, so none is named: its show and undo would both be not_found.
        #expect(!error.errorBody.message.contains("stored its suggestions"), "\(error.errorBody.message)")
        #expect(!error.errorBody.message.contains(SpeakerBackfillService.reviewBatchPrefix), "\(error.errorBody.message)")
        let fix = error.errorBody.fix ?? ""
        #expect(!fix.contains(SpeakerBackfillService.reviewBatchPrefix), "\(fix)")
        #expect(!fix.contains("speakers review undo"), "\(fix)")
    }

    @Test("a review whose store failure left its suggestions but none of its prints says the rows could not be removed and names the undo")
    func runStoreFailureThatLeftOnlySuggestionsNamesTheUndo() async throws {
        // The batch list is built from the prints, so once the run's prints are gone only the read of
        // its suggestions can tell that rows remain. The removal then fails, so the suggestions stay.
        let prefix = SpeakerBackfillService.reviewBatchPrefix
        let kept = try await runFailingOnTheSecondMeeting(
            "DELETE FROM meeting_speaker_voiceprints WHERE substr(batch_id, 1, \(prefix.count)) = '\(prefix)'; "
                + "DROP TABLE meeting_speaker_rejections; DROP TABLE meeting_people_merge_speaker_rows"
        )
        let store = kept.world.fixture.store
        #expect(try store.speakerReviewBatches().isEmpty)
        // The newest meeting is reviewed first, so the rows that stay may be on any meeting of the run.
        let batch = try #require(try store.recentMeetings().flatMap { try store.speakerAssignments(meetingID: $0.id) }.compactMap(\.batchID).first { $0.hasPrefix(prefix) })
        #expect(try !store.speakerBatchAssignments(batchID: batch).isEmpty)

        #expect(kept.error.exitCode == 6)
        #expect(kept.error.errorBody.message.contains("could not be removed"), "\(kept.error.errorBody.message)")
        #expect(!kept.error.errorBody.message.contains("left no row behind"), "\(kept.error.errorBody.message)")
        #expect(kept.error.errorBody.fix == "Run `muesli-cli speakers review undo \(batch)\(kept.world.context.storeArguments)`.")
        #expect(kept.notices == 1)
    }

    @Test("a run with --limit 0 is invalid input before any store check, even when the store is missing")
    func runLimitIsCheckedBeforeTheStore() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-review-missing-\(UUID().uuidString)", isDirectory: true)
        let missing = directory.appendingPathComponent("muesli.db")
        let quiet = SpeakerReviewEnvironment(modelsCached: true, diarize: { _ in (segments: [], prints: [:]) }, fileExists: { _ in true }, progress: { _ in })

        let status = await asyncExitStatus {
            _ = try await SpeakerCLI.reviewRun(
                context: CLIContext(dbPath: missing.path, supportDir: directory.path),
                limit: 0,
                dryRun: false,
                allowDownload: false,
                environment: quiet,
                notify: {}
            )
        }
        #expect(status == 4)

        // The run command ignores SIGINT, as it does until the process exits.
        let previous = signal(SIGINT, { _ in })
        defer { signal(SIGINT, previous) }
        for dryRun in [false, true] {
            let arguments = ["--limit", "0", "--db-path", missing.path, "--support-dir", directory.path] + (dryRun ? ["--dry-run"] : [])
            let commandStatus = await asyncExitStatus { try await SpeakersReviewRunCommand.parse(arguments).run() }
            #expect(commandStatus == 4, "dry run: \(dryRun)")
        }
        #expect(!FileManager.default.fileExists(atPath: missing.path))
    }
}
