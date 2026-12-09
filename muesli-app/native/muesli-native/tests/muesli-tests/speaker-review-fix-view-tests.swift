// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Review Fix View Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

/// Records that the undo of a cancelled run ran and the batch it was told to remove, so a
/// test can see that closing the sheet reached a run still in flight without waiting on a
/// database write.
private actor ReviewUndoRecorder {
    private var ran = false
    private var batchID: String?

    func markRan(batchID: String) {
        ran = true
        self.batchID = batchID
    }

    func hasRun() -> Bool {
        ran
    }

    func undoBatchID() -> String? {
        batchID
    }
}

/// Holds a names read open until the test lets it continue, so a cancellation can land
/// while the read is in flight rather than before it starts.
private actor ReviewReadGate {
    private var held = false
    private var opened = false
    private var release: CheckedContinuation<Void, Never>?

    var hasHeld: Bool {
        held
    }

    func hold() async {
        guard !opened else { return }
        held = true
        await withCheckedContinuation { continuation in
            release = continuation
        }
    }

    func open() {
        opened = true
        release?.resume()
        release = nil
    }
}

@MainActor
@Suite("Speaker review fixes in the views", .serialized)
struct SpeakerReviewFixViewTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-review-fix-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore, rawTranscript: String = "") throws -> Int64 {
        try store.insertMeeting(
            title: "synthetic-meeting",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: rawTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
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

    private func makeController() throws -> MuesliController {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-review-fix-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: root.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: root)
        configStore.save(AppConfig())
        return MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )
    }

    /// A meeting whose summary never arrived, so its notes fall back to the raw transcript.
    private func makeMeetingRecord(rawTranscript: String) -> MeetingRecord {
        MeetingRecord(
            id: 1,
            title: "synthetic-meeting",
            startTime: "2026-04-14T10:00:00",
            durationSeconds: 60,
            rawTranscript: rawTranscript,
            formattedNotes: "",
            wordCount: 6,
            folderID: nil
        )
    }

    @Test("clearing a shown name acts on the applied row, not a suggestion on another route")
    func clearActsOnTheAppliedRow() async throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:person-a", name: "Person A")
        let personB = try makePerson(in: store, meetingID: meetingID, identifier: "contact:person-b", name: "Person B")
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID, route: .system, speakerLabel: "Speaker 1",
            personID: personB, source: .user, state: .applied, locked: true))
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID, route: .microphone, speakerLabel: "Speaker 1",
            personID: personA, source: .voice, state: .suggested))

        let model = MeetingSpeakerNamesModel(meetingID: meetingID, databaseURL: store.resolvedDatabaseURL)
        await model.reload()
        try #require(model.displayName(for: "Speaker 1") == "Person B")

        await model.clear(label: "Speaker 1")

        #expect(model.displayName(for: "Speaker 1") == "Speaker 1", "The shown name stayed")
        let rows = try store.speakerAssignments(meetingID: meetingID)
        #expect(rows.map(\.personID) == [personA], "The suggestion was removed instead of the name")
    }

    @Test("accepting a chip acts on that chip's route")
    func acceptActsOnTheChipRoute() async throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-a",
            name: "Person A"
        )
        let personB = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-b",
            name: "Person B"
        )
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .microphone,
            speakerLabel: "Speaker 1",
            personID: personA,
            source: .voice,
            state: .suggested
        ))
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .system,
            speakerLabel: "Speaker 1",
            personID: personB,
            source: .voice,
            state: .suggested
        ))

        let model = MeetingSpeakerNamesModel(meetingID: meetingID, databaseURL: store.resolvedDatabaseURL)
        await model.reload()
        try #require(model.suggestions.count == 2)

        await model.accept(label: "Speaker 1", route: .system)

        #expect(model.displayName(for: "Speaker 1") == "Person B")
        let applied = try store.speakerAssignments(meetingID: meetingID).filter { $0.state == .applied }
        let appliedPeople = Set(applied.map { $0.personID })
        let appliedRoutes = Set(applied.map { $0.route })
        #expect(appliedPeople == [personB], "The other route's suggestion was accepted")
        #expect(appliedRoutes == [.system])
    }

    @Test("a names load that was cancelled returns nothing")
    func cancelledLoadReturnsNothing() async throws {
        let controller = try makeController()
        let meetingID = try makeMeeting(in: controller.speakerIdentityStore)
        let gate = ReviewReadGate()

        // The load argument holds the read open, so the cancellation lands while it runs.
        let cancelled = Task {
            let heldLoad: MeetingSpeakerNamesLoader = { id, owner in
                await gate.hold()
                return await MeetingSpeakerNamesModel.loaded(meetingID: id, controller: owner)
            }
            return await MeetingSpeakerNamesModel.loadedUnlessCancelled(
                meetingID: meetingID,
                controller: controller,
                load: heldLoad
            )
        }

        var held = await gate.hasHeld
        let heldDeadline = Date().addingTimeInterval(10)
        while !held, Date() < heldDeadline {
            try await Task.sleep(for: .milliseconds(10))
            held = await gate.hasHeld
        }
        #expect(held, "The read never started, so the cancellation met nothing in flight")

        cancelled.cancel()
        await gate.open()
        let cancelledModel = await cancelled.value
        #expect(cancelledModel == nil, "A cancelled load must not hand back a model")

        let loaded = await MeetingSpeakerNamesModel.loadedUnlessCancelled(
            meetingID: meetingID,
            controller: controller
        )
        #expect(loaded?.meetingID == meetingID)
    }

    @Test("the raw transcript notes fallback shows applied names")
    func rawTranscriptFallbackShowsAppliedNames() {
        let meeting = makeMeetingRecord(rawTranscript: "[00:00:01] Speaker 1: words")
        let names = ["Speaker 1": "Person A"]

        let notes = MeetingDetailView.notesDisplayContent(for: meeting, citation: nil, speakerNames: names)
        #expect(notes.contains("Person A: words"), "The notes fallback kept the label")

        let copied = MeetingDetailView.copyContent(for: meeting, content: .notes, speakerNames: names)
        #expect(copied.contains("Person A: words"), "Copying the notes kept the label")
    }

    @Test("closing the sheet cancels a run in flight")
    func closingTheSheetCancelsTheRun() async throws {
        let recorder = ReviewUndoRecorder()
        let model = SpeakerBackfillReviewModel(
            controller: try makeController(),
            cancelUndo: { _, batchID in await recorder.markRan(batchID: batchID) }
        )

        // No suspension between the two calls, so closing the sheet meets a run still in flight.
        model.start()
        #expect(model.phase != .idle, "The run never started")
        model.sheetClosed()

        // The run is detached, so the undo can land well after the sheet closed.
        var ran = await recorder.hasRun()
        let deadline = Date().addingTimeInterval(30)
        while !ran, Date() < deadline {
            try await Task.sleep(for: .milliseconds(10))
            ran = await recorder.hasRun()
        }

        #expect(ran, "Closing the sheet left the run in flight")
        #expect(model.phase == .idle, "Closing the sheet left the review out of its idle state")
        let batchID = await recorder.undoBatchID()
        #expect(batchID?.isEmpty == false, "The undo named no batch to remove")
    }

    @Test("the skipped line names both causes")
    func skippedLineNamesBothCauses() {
        let oneMeeting = SpeakerBackfillReviewModel.skippedSummary(1)
        #expect(oneMeeting == "1 skipped: the recording or the transcript could not be used.")

        let severalMeetings = SpeakerBackfillReviewModel.skippedSummary(3)
        #expect(severalMeetings == "3 skipped: the recording or the transcript could not be used.")
    }
}
