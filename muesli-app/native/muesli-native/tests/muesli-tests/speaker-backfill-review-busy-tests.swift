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

/// Counts the diarizer calls and holds every call from a chosen one onward, so a pass
/// can be cancelled while the rows of its earlier meeting are already stored. The hold
/// ends on a release or on the cancellation of the run it holds, and only the second way
/// proves that the pass stopped by itself.
private actor DiarizeGate {
    private(set) var entries = 0
    /// True once a held run saw its own cancellation, so a test can release only after the
    /// run has observed the Cancel of its pass.
    private(set) var sawCancellation = false
    private let holdsFrom: Int
    private var isReleased = false

    init(holdsFrom: Int) {
        self.holdsFrom = holdsFrom
    }

    func enter() async {
        entries += 1
        guard entries >= holdsFrom, !isReleased else { return }
        // Polling keeps the flag of the calling task readable, because the run reads that
        // same flag at the top of its next meeting.
        let deadline = Date().addingTimeInterval(60)
        while !isReleased, !Task.isCancelled, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        guard Task.isCancelled else { return }
        sawCancellation = true
    }

    func release() {
        isReleased = true
    }

    func waitUntilEntries(_ target: Int, within seconds: Double = 30) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while entries < target, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return entries >= target
    }

    func waitForCancellation(within seconds: Double = 30) async -> Bool {
        let deadline = Date().addingTimeInterval(seconds)
        while !sawCancellation, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return sawCancellation
    }
}

/// A unit vector keeps two synthetic voices either identical or far apart.
private func syntheticBasisVector(at index: Int) -> [Float] {
    var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
    values[index] = 1
    return values
}

/// Two speakers alternate every twenty seconds, and each carries a distinct voice, so
/// only the taught one matches a person.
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

/// Four labelled lines twenty seconds apart, so a pass stores a print for each label of
/// a meeting and has a span to align the diarized speakers with.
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

    /// A person learns a voice only from a print the user confirmed, so the teaching
    /// meeting carries its own print and its own confirmation.
    private func teachVoice(in store: DictationStore) throws {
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
                participantIdentifier: "contact:person-a",
                displayName: "Person A",
                emailAddress: nil
            )
        )
        let matches = try store.searchMeetingPeople(query: "Person A")
        let personID = try #require(matches.first { $0.displayName == "Person A" }?.personID)
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: "Speaker 1",
                speakerKey: "mixed:a",
                embedding: syntheticBasisVector(at: 0),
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
    }

    /// A kept recording that exists on disk lets a pass reach its diarizer, and the time
    /// stamped transcript gives the labels a span to align with.
    private func seedReviewCandidate(
        in store: DictationStore,
        title: String,
        start: Date
    ) throws -> Int64 {
        let recording = FileManager.default.temporaryDirectory
            .appendingPathComponent("synthetic-backfill-recording-" + UUID().uuidString + ".m4a")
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

    /// Three kept meetings. The candidate list runs newest first, so a pass that is not
    /// stopped reaches the earliest of them last, after the two whose rows it stored.
    private func seedThreeReviewCandidates(
        in store: DictationStore
    ) throws -> (first: Int64, second: Int64, third: Int64) {
        let first = try seedReviewCandidate(
            in: store,
            title: "Synthetic first meeting",
            start: Date(timeIntervalSince1970: 1_775_000_000)
        )
        let second = try seedReviewCandidate(
            in: store,
            title: "Synthetic second meeting",
            start: Date(timeIntervalSince1970: 1_775_003_600)
        )
        let third = try seedReviewCandidate(
            in: store,
            title: "Synthetic third meeting",
            start: Date(timeIntervalSince1970: 1_774_996_400)
        )
        return (first: first, second: second, third: third)
    }

    @Test("Cancel removes the rows of its run through the service")
    func cancelRemovesTheRowsItsRunWrote() async throws {
        let fixture = try makeFixture()
        try teachVoice(in: fixture.store)
        let (first, second, third) = try seedThreeReviewCandidates(in: fixture.store)
        let gate = DiarizeGate(holdsFrom: 2)
        // Without a cancelUndo the model runs the service's own undo. The gate holds the
        // second meeting, so the run is still in flight with the first meeting's rows stored.
        let model = SpeakerBackfillReviewModel(
            controller: fixture.controller,
            diarize: { _ in
                await gate.enter()
                return syntheticDiarization()
            }
        )

        await model.loadCandidates()
        try #require(model.candidateCount == 3, "Every seeded meeting must be offered for review")
        try #require(model.canStart, "Start must be offered while nothing runs")

        model.start()
        // The second meeting is diarized only after the first one's rows are stored.
        let reachedSecond = await gate.waitUntilEntries(2)
        try #require(reachedSecond, "The pass never reached its second meeting")

        let writtenFirst = try fixture.store.speakerVoiceprints(meetingID: first)
        let writtenSecond = try fixture.store.speakerVoiceprints(meetingID: second)
        let written = writtenFirst + writtenSecond
        try #require(!written.isEmpty, "The pass stored no print of its batch")
        let storedPrint = try #require(written.first)
        let batchID = try #require(storedPrint.batchID)
        let namedFirst = try fixture.store.speakerAssignments(meetingID: first)
        let namedSecond = try fixture.store.speakerAssignments(meetingID: second)
        let named = namedFirst + namedSecond
        try #require(
            named.contains { $0.batchID == batchID },
            "The pass stored no name of its batch"
        )

        model.cancel()
        #expect(model.isWorking, "Cancel must keep the review busy while the undo runs")
        // The run leaves its hold on its own once it sees the cancellation, so the third
        // meeting is reached only by a run that ignored Cancel.
        let sawCancel = await gate.waitForCancellation()
        await gate.release()
        try #require(sawCancel, "The run never saw the cancellation of its pass")

        // The run is detached at utility priority, so a busy test host can hold it for seconds.
        // The loop still ends as soon as the undo does.
        var isSettled = !model.isWorking
        let deadline = Date().addingTimeInterval(30)
        while !isSettled, Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
            isSettled = !model.isWorking
        }
        try #require(isSettled, "The review was still working when its undo deadline ran out")

        let diarized = await gate.entries
        #expect(diarized == 2, "A cancelled pass must not reach a third meeting")

        let remainingFirst = try fixture.store.speakerVoiceprints(meetingID: first)
        let remainingSecond = try fixture.store.speakerVoiceprints(meetingID: second)
        #expect(
            (remainingFirst + remainingSecond).isEmpty,
            "Cancel left the prints of its run behind"
        )
        let remainingThird = try fixture.store.speakerVoiceprints(meetingID: third)
        #expect(
            remainingThird.isEmpty,
            "A cancelled pass must leave no print of the third meeting"
        )
        let namesFirst = try fixture.store.speakerAssignments(meetingID: first)
        let namesSecond = try fixture.store.speakerAssignments(meetingID: second)
        #expect(
            (namesFirst + namesSecond).filter { $0.batchID == batchID }.isEmpty,
            "Cancel left the names of its run behind"
        )
        #expect(model.errorMessage == nil, "The undo of the run reported a failure")
    }

    /// A pass with no Cancel walks the whole candidate list, so the count of a cancelled
    /// pass is a real stop and not the end of the list.
    @Test("A pass that is never cancelled diarizes every meeting")
    func uncancelledPassDiarizesEveryMeeting() async throws {
        let fixture = try makeFixture()
        try teachVoice(in: fixture.store)
        let (_, _, third) = try seedThreeReviewCandidates(in: fixture.store)
        // The gate only counts here, so no call is held and the whole pass runs through.
        let gate = DiarizeGate(holdsFrom: .max)
        let model = SpeakerBackfillReviewModel(
            controller: fixture.controller,
            diarize: { _ in
                await gate.enter()
                return syntheticDiarization()
            }
        )

        await model.loadCandidates()
        try #require(model.candidateCount == 3, "Every seeded meeting must be offered for review")
        model.start()

        var isFinished = model.phase == .finished
        let deadline = Date().addingTimeInterval(30)
        while !isFinished, Date() < deadline {
            try await Task.sleep(for: .milliseconds(20))
            isFinished = model.phase == .finished
        }
        try #require(isFinished, "The pass never finished")

        let diarized = await gate.entries
        #expect(diarized == 3, "A pass that is never cancelled must diarize every meeting")
        let thirdPrints = try fixture.store.speakerVoiceprints(meetingID: third)
        #expect(!thirdPrints.isEmpty, "A finished pass must store the last meeting's prints")
        let report = try #require(model.report, "A finished pass must file a report")
        #expect(report.cancelled == false, "A finished pass must not report a cancellation")
    }
}
