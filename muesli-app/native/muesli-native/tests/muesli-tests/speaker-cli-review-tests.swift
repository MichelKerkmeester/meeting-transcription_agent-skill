// ───────────────────────────────────────────────────────────────
// MODULE: Speaker CLI Review Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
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
        environment env: SpeakerReviewEnvironment? = nil
    ) async throws -> SpeakerReviewRunPayload {
        try await SpeakerCLI.reviewRun(
            context: world.context,
            limit: limit,
            dryRun: dryRun,
            allowDownload: allowDownload,
            environment: env ?? environment(world),
            notify: {}
        )
    }

    // MARK: run

    @Test("a review stores a suggestion from the stored voice, names nothing and reports progress per meeting")
    func runSuggestsAndNamesNothing() async throws {
        let world = try world()
        let lines = Box<[String]>([])

        let payload = try await run(world, environment: environment(world, lines: lines))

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
        #expect(payload.undo == "muesli-cli speakers review undo \(try #require(payload.batchID))")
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
    }

    @Test("a limit keeps the newest meetings")
    func runLimit() async throws {
        let world = try world(extraMeetings: 2)
        let newest = try #require(try world.fixture.store.recentMeetings().first { $0.title == "Kept recording 3" })

        let payload = try await run(world, limit: 1)

        #expect(payload.reviewedMeetings == [newest.id])
    }

    @Test("a review without the speaker model stops unless a download is allowed")
    func runNeedsTheModel() async throws {
        let world = try world()
        let calls = Box(0)

        await #expect(throws: CLIError.self) {
            _ = try await self.run(world, environment: self.environment(world, cached: false, calls: calls))
        }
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

    @Test("an interrupt that arrives after the last meeting still removes every row")
    func runInterruptAfterTheWorkRemovesTheRows() async throws {
        let world = try world()
        let fake = diarization(world.fixture)
        let env = SpeakerReviewEnvironment(
            modelsCached: true,
            diarize: { _ in kill(getpid(), SIGINT); try await Task.sleep(nanoseconds: 300_000_000); return fake },
            fileExists: { _ in true },
            progress: { _ in }
        )

        let payload = try await run(world, environment: env)

        #expect(payload.interrupted && payload.cancelled)
        #expect(payload.batchID == nil && payload.suggestions.isEmpty)
        #expect(try world.fixture.store.speakerReviewBatches().isEmpty)
        #expect(try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID).isEmpty)
    }

    @Test("an interrupt that the service did not see is settled by removing the rows, and a failed removal names the undo command")
    func interruptSettlement() throws {
        struct Boom: Error {}
        func report(cancelled: Bool) -> SpeakerBackfillReport {
            SpeakerBackfillReport(batchID: "b1", suggestions: [], reviewedMeetingIDs: [1], skippedMeetingIDs: [], cancelled: cancelled)
        }
        let removed = Box(0)

        #expect(try SpeakerCLI.settleInterruptedRun(interrupted: true, report: report(cancelled: false), batchID: "b1", undo: { removed.value += 1 }))
        #expect(removed.value == 1)
        #expect(try SpeakerCLI.settleInterruptedRun(interrupted: true, report: report(cancelled: true), batchID: "b1", undo: { removed.value += 1 }))
        #expect(try SpeakerCLI.settleInterruptedRun(interrupted: false, report: report(cancelled: false), batchID: "b1", undo: { removed.value += 1 }) == false)
        #expect(removed.value == 1)
        do {
            _ = try SpeakerCLI.settleInterruptedRun(interrupted: true, report: report(cancelled: false), batchID: "b1", undo: { throw Boom() })
            Issue.record("a failed removal must throw")
        } catch let error as CLIError {
            #expect(error.errorBody.fix?.contains("speakers review undo b1") == true)
        }
    }

    @Test("a review with voice memory off is refused")
    func runNeedsVoiceMemory() async throws {
        let world = try world(voiceMemory: false)
        await #expect(throws: CLIError.self) { _ = try await self.run(world) }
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
                while true { try await Task.sleep(nanoseconds: 20_000_000) }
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
        #expect(throws: CLIError.self) { try SpeakerCLI.reviewShow(context: world.context, batchID: "no-such-batch") }
    }

    @Test("accepting a review applies each suggestion, a dry run changes nothing and the batch id stays")
    func acceptBatch() async throws {
        let world = try world()
        let batch = try await reviewed(world)

        let dry = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: true, notify: {})
        #expect(dry.dryRun && dry.items.count == 1)
        #expect(try SpeakerCLI.reviewShow(context: world.context, batchID: batch).rows[0].state == "suggested")

        let notices = Box(0)
        let done = try SpeakerCLI.reviewDecide(context: world.context, batchID: batch, decision: .accept, dryRun: false, notify: { notices.value += 1 })
        #expect(done.items.count == 1 && notices.value == 1)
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
        let label = try #require(try SpeakerCLI.show(context: world.context, meetingID: world.meetingID).labels.first { $0.label == "Speaker 1" })
        #expect(label.personID == nil)
        #expect(label.rejected.map(\.personID) == [bob])
        #expect(throws: CLIError.self) { try SpeakerCLI.reviewUndo(context: world.context, batchID: batch, dryRun: false, notify: {}) }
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
}
