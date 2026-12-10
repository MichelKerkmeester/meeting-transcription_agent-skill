// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Surface State Tests
// ───────────────────────────────────────────────────────────────
import AVFoundation
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliNativeApp

/// Opens a recording like the real player but reports that the audio output refused to start.
private final class RefusedStartPlayer: AVAudioPlayer {
    override func play() -> Bool { false }
}

/// Set once the follow loop listens for name changes.
@MainActor
private final class ListeningFlag {
    var isSet = false
}

/// What a person sees on the speaker surfaces while a read is pending, after a read failed and
/// after a change made elsewhere.
@MainActor
@Suite("Speaker surface states", .serialized)
struct SpeakerSurfaceStateTests {

    // MARK: - Calibration card

    @Test("The calibration card waits while people with voices have no calibration yet")
    func calibrationCardWaitsForItsRead() {
        #expect(PeopleViewModel.calibrationCard(
            summary: nil, failed: false, peopleLoaded: true, peopleLoadFailed: false, peopleCount: 2
        ) == .loading)
        #expect(PeopleViewModel.calibrationCard(
            summary: nil, failed: false, peopleLoaded: false, peopleLoadFailed: false, peopleCount: 0
        ) == .loading)
    }

    @Test("The calibration card says it could not be computed after a failed People read")
    func calibrationCardAfterFailedPeopleRead() {
        #expect(PeopleViewModel.calibrationCard(
            summary: nil, failed: false, peopleLoaded: false, peopleLoadFailed: true, peopleCount: 0
        ) == .failed)
        #expect(PeopleViewModel.calibrationCard(
            summary: nil, failed: true, peopleLoaded: true, peopleLoadFailed: false, peopleCount: 2
        ) == .failed)
    }

    @Test("A forget whose re-read fails leaves no calibration card waiting forever")
    func calibrationCardAfterForgetWithFailedReread() {
        #expect(PeopleViewModel.calibrationCard(
            summary: nil, failed: false, peopleLoaded: true, peopleLoadFailed: true, peopleCount: 2
        ) == .failed)
    }

    @Test("The calibration card asks for more samples only when the samples are really too few")
    func calibrationCardTooFew() {
        #expect(PeopleViewModel.calibrationCard(
            summary: nil, failed: false, peopleLoaded: true, peopleLoadFailed: false, peopleCount: 0
        ) == .tooFew)
        let oneMeeting = VoiceCalibrationSummary(sampleCount: 1, meetingCount: 1, rows: [])
        #expect(PeopleViewModel.calibrationCard(
            summary: oneMeeting, failed: false, peopleLoaded: true, peopleLoadFailed: false, peopleCount: 1
        ) == .tooFew)
    }

    @Test("A People page with voices shows no too-few note before its calibration ran")
    func loadedPageWaitsForCalibration() async throws {
        let (store, root) = try makeStore()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try teachVoice(in: store, name: "Person A", identifier: "contact:person-a", axis: 0)
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)

        await model.reload()

        #expect(model.people.count == 1)
        #expect(model.calibrationCard == .loading)
    }

    // MARK: - Forget all voices

    @Test("Forget all voices stays available after a failed People read")
    func forgetAllAfterFailedRead() {
        #expect(ForgetAllVoicesButton.isDisabled(loadFailed: true, peopleEmpty: true, unnamedEmpty: true) == false)
        #expect(ForgetAllVoicesButton.isDisabled(loadFailed: false, peopleEmpty: true, unnamedEmpty: true))
        #expect(ForgetAllVoicesButton.isDisabled(loadFailed: false, peopleEmpty: false, unnamedEmpty: true) == false)
        #expect(ForgetAllVoicesButton.isDisabled(loadFailed: false, peopleEmpty: true, unnamedEmpty: false) == false)
    }

    // MARK: - Failed People read

    @Test("Picking a person keeps the note that the People list could not be read")
    func selectionKeepsFailedReadNote() async throws {
        let (store, root) = try makeStore()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try teachVoice(in: store, name: "Person A", identifier: "contact:person-a", axis: 0)
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        await model.reload()
        #expect(model.people.count == 1)

        try runSQL("DROP TABLE meeting_speaker_voiceprints", in: store)
        await model.reload()
        #expect(model.loadFailed)
        let note = try #require(model.errorMessage)

        await model.select(personID: nil)

        #expect(model.errorMessage == note, "The outdated list lost the note that marks it")
    }

    @Test("A calibration that works again takes back the failure note")
    func calibrationRecoveryClearsNote() async throws {
        let (store, root) = try makeStore()
        defer { try? FileManager.default.removeItem(at: root) }
        _ = try teachVoice(in: store, name: "Person A", identifier: "contact:person-a", axis: 0)
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        await model.reload()

        try runSQL("ALTER TABLE meeting_speaker_voiceprints RENAME TO meeting_speaker_voiceprints_unreadable", in: store)
        await model.loadCalibration(margin: 0.05)
        #expect(model.errorMessage == PeopleViewModel.calibrationFailureMessage)

        try runSQL("ALTER TABLE meeting_speaker_voiceprints_unreadable RENAME TO meeting_speaker_voiceprints", in: store)
        await model.loadCalibration(margin: 0.05)

        #expect(model.calibrationFailed == false)
        #expect(model.errorMessage == nil, "The page kept a failure note after the calibration worked")
    }

    // MARK: - Suggestion chips

    @Test("A second press of a suggestion's accept reports no failure for the name the first press saved")
    func repeatedAcceptIsNotAFailure() async throws {
        let (store, root) = try makeStore()
        defer { try? FileManager.default.removeItem(at: root) }
        let personID = try teachVoice(in: store, name: "Person A", identifier: "contact:person-a", axis: 0)
        let meetingID = try insertMeeting(in: store, title: "Synthetic suggested meeting")
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: personID,
                score: 0.7,
                source: .voice,
                state: .suggested,
                locked: false,
                batchID: nil
            )
        )
        let model = MeetingSpeakerNamesModel(meetingID: meetingID, databaseURL: store.resolvedDatabaseURL)
        await model.reload()

        // Both presses come from the chip the first read drew, before the accept redraws it.
        await model.accept(label: "Speaker 1", route: .system, personID: personID)
        await model.accept(label: "Speaker 1", route: .system, personID: personID)

        #expect(model.errorMessage == nil, "The second press reported a failure for a saved name")
        let applied = try store.speakerAssignments(meetingID: meetingID).filter { $0.state == .applied }
        #expect(applied.map(\.personID) == [personID])
    }

    @Test("Accepting a chip never applies a person the chip did not show")
    func acceptRefusesAChangedSuggestion() async throws {
        let (store, root) = try makeStore()
        defer { try? FileManager.default.removeItem(at: root) }
        let shownID = try teachVoice(in: store, name: "Person A", identifier: "contact:person-a", axis: 0)
        let newerID = try teachVoice(in: store, name: "Person B", identifier: "contact:person-b", axis: 1)
        let meetingID = try insertMeeting(in: store, title: "Synthetic suggested meeting")
        let model = MeetingSpeakerNamesModel(meetingID: meetingID, databaseURL: store.resolvedDatabaseURL)
        await model.reload()

        // The chip showed the first person, and a newer pass replaced the suggestion since.
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: newerID,
                score: 0.7,
                source: .voice,
                state: .suggested,
                locked: false,
                batchID: nil
            )
        )
        await model.accept(label: "Speaker 1", route: .system, personID: shownID)

        let rows = try store.speakerAssignments(meetingID: meetingID)
        #expect(rows.allSatisfy { $0.state != .applied }, "An accept applied a person the chip never showed")
        #expect(model.errorMessage != nil)
    }

    // MARK: - Last review undo

    @Test("A failed undo shows its line only under the review it failed for")
    func undoFailureBelongsToItsReview() {
        #expect(PeopleView.showsUndoFailure(failedBatchID: "batch-1", shownBatchID: "batch-1"))
        #expect(PeopleView.showsUndoFailure(failedBatchID: "batch-1", shownBatchID: "batch-2") == false)
        #expect(PeopleView.showsUndoFailure(failedBatchID: nil, shownBatchID: "batch-1") == false)
    }

    // MARK: - People page follows changes

    @Test("The People page shows a voice confirmed elsewhere while it is open")
    func peoplePageFollowsNameChanges() async throws {
        let (store, root) = try makeStore()
        defer { try? FileManager.default.removeItem(at: root) }
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        await model.reload()
        #expect(model.people.isEmpty)
        let following = try await startFollowing(model)
        defer { following.cancel() }

        // The confirmation posts the shared change notification, as a stop or a meeting view does.
        _ = try teachVoice(in: store, name: "Person A", identifier: "contact:person-a", axis: 0)

        let followed = await poll(timeout: 10) { model.people.count == 1 }
        #expect(followed, "The open People page kept the list it read before the change")
    }

    @Test("An open person page shows a sample confirmed elsewhere")
    func personPageFollowsNameChanges() async throws {
        let (store, root) = try makeStore()
        defer { try? FileManager.default.removeItem(at: root) }
        let personID = try teachVoice(in: store, name: "Person A", identifier: "contact:person-a", axis: 0)
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        await model.reload()
        await model.select(personID: personID)
        #expect(model.samples.count == 1)
        let following = try await startFollowing(model)
        defer { following.cancel() }

        try confirmAnotherSample(in: store, personID: personID, axis: 0)

        let followed = await poll(timeout: 10) { model.samples.count == 2 }
        #expect(followed, "The open person page kept the samples it read before the change")
    }

    // MARK: - Sample playback

    @Test("A sample whose sound output refuses to start says so and shows no stop control")
    func refusedStartIsReported() async throws {
        let url = try writeSilentRecording(seconds: 3)
        defer { try? FileManager.default.removeItem(at: url) }
        let player = SpeakerSamplePlayer(makePlayer: { try RefusedStartPlayer(contentsOf: $0) })

        let result = await player.play(sampleID: 7, recordingURL: url, start: 0.5, end: 2.5)

        #expect(result == .couldNotStart)
        #expect(player.playingSampleID == nil)
    }

    // MARK: - Older meetings review

    @Test("A review that could use no meeting does not claim that no voice matched")
    func reviewWithNoUsableMeeting() {
        let nothingReviewed = SpeakerBackfillReport(
            batchID: "synthetic", suggestions: [], reviewedMeetingIDs: [], skippedMeetingIDs: [1, 2], cancelled: false
        )
        let reviewed = SpeakerBackfillReport(
            batchID: "synthetic", suggestions: [], reviewedMeetingIDs: [1], skippedMeetingIDs: [2], cancelled: false
        )

        #expect(SpeakerBackfillReviewModel.noSuggestionNote(nothingReviewed) == "No meeting could be reviewed.")
        #expect(SpeakerBackfillReviewModel.noSuggestionNote(reviewed) == "No stored voice matched these meetings.")
    }

    @Test("A failed candidate reload drops the old count and keeps Start off")
    func failedCandidateReloadDropsCount() async throws {
        let (controller, store, root) = try makeController()
        defer { try? FileManager.default.removeItem(at: root) }
        try seedReviewCandidate(in: store, root: root)
        let model = SpeakerBackfillReviewModel(controller: controller, diarize: { _ in
            (segments: [], prints: [:])
        })
        await model.loadCandidates()
        #expect(model.candidateCount == 1)
        #expect(model.canStart)

        // Listing reads each meeting's prints, so a missing table fails the next read.
        try runSQL("DROP TABLE meeting_speaker_voiceprints", in: store)
        await model.loadCandidates()

        #expect(model.errorMessage != nil)
        #expect(model.candidateCount == nil, "The sheet kept a count it could no longer read")
        #expect(model.canStart == false)
    }

    // MARK: - Person picker

    @Test("The person picker waits for its first read before it says there is nobody")
    func pickerWaitsForFirstRead() {
        #expect(MeetingSpeakerAssignmentView.listState(loaded: false, failed: false, rowCount: 0, query: "") == .loading)
        #expect(MeetingSpeakerAssignmentView.listState(loaded: false, failed: false, rowCount: 0, query: "a") == .loading)
        #expect(MeetingSpeakerAssignmentView.listState(loaded: true, failed: false, rowCount: 0, query: "")
            == .empty("No people yet. Add people to a meeting first."))
        #expect(MeetingSpeakerAssignmentView.listState(loaded: true, failed: false, rowCount: 0, query: "a")
            == .empty("No one matches that search."))
        #expect(MeetingSpeakerAssignmentView.listState(loaded: true, failed: true, rowCount: 0, query: "") == .failed)
        #expect(MeetingSpeakerAssignmentView.listState(loaded: true, failed: false, rowCount: 2, query: "") == .rows)
    }

    @Test("The person picker list grows with its rows and scrolls past the limit")
    func pickerListHeight() {
        let row = MeetingSpeakerAssignmentView.rowHeight
        let limit = MeetingSpeakerAssignmentView.visibleRowLimit
        // A popover takes its content's ideal height, so a list without one collapses to a sliver.
        #expect(MeetingSpeakerAssignmentView.listHeight(rowCount: 1) == row)
        #expect(MeetingSpeakerAssignmentView.listHeight(rowCount: 5) == 5 * row)
        #expect(MeetingSpeakerAssignmentView.listHeight(rowCount: limit) == CGFloat(limit) * row)
        #expect(MeetingSpeakerAssignmentView.listHeight(rowCount: 40) == CGFloat(limit) * row)
        #expect(MeetingSpeakerAssignmentView.listHeight(rowCount: 0) == MeetingSpeakerAssignmentView.messageHeight)
        #expect(MeetingSpeakerAssignmentView.isReadCapped(rowCount: MeetingSpeakerAssignmentView.readLimit))
        #expect(!MeetingSpeakerAssignmentView.isReadCapped(rowCount: 40))
    }

    @Test("Arrow keys move the picker highlight one row and stop at the ends")
    func pickerHighlightMoves() {
        let ids = ["a", "b", "c"]
        #expect(MeetingSpeakerAssignmentView.movedHighlight(nil, by: 1, in: ids) == "a")
        #expect(MeetingSpeakerAssignmentView.movedHighlight(nil, by: -1, in: ids) == "c")
        #expect(MeetingSpeakerAssignmentView.movedHighlight("a", by: 1, in: ids) == "b")
        #expect(MeetingSpeakerAssignmentView.movedHighlight("c", by: 1, in: ids) == "c")
        #expect(MeetingSpeakerAssignmentView.movedHighlight("a", by: -1, in: ids) == "a")
        #expect(MeetingSpeakerAssignmentView.movedHighlight("gone", by: 1, in: ids) == "a")
        #expect(MeetingSpeakerAssignmentView.movedHighlight("a", by: 1, in: []) == nil)
    }

    @Test("A new read keeps the highlighted person, or starts at the first match")
    func pickerHighlightAfterRead() {
        #expect(MeetingSpeakerAssignmentView.keptHighlight("b", in: ["a", "b"]) == "b")
        #expect(MeetingSpeakerAssignmentView.keptHighlight("gone", in: ["a", "b"]) == "a")
        #expect(MeetingSpeakerAssignmentView.keptHighlight(nil, in: ["a", "b"]) == "a")
        #expect(MeetingSpeakerAssignmentView.keptHighlight("a", in: []) == nil)
    }

    @Test("Return picks only from rows read for the text in the field")
    func pickerReturnChoice() {
        #expect(MeetingSpeakerAssignmentView.returnChoice(highlighted: "a", ids: ["a"], loadedQuery: "fe", query: "fe") == "a")
        // Inside the typing pause the rows still answer the earlier text, so Return waits.
        #expect(MeetingSpeakerAssignmentView.returnChoice(highlighted: "a", ids: ["a"], loadedQuery: "f", query: "fe") == nil)
        #expect(MeetingSpeakerAssignmentView.returnChoice(highlighted: nil, ids: ["a"], loadedQuery: "", query: "") == nil)
        #expect(MeetingSpeakerAssignmentView.returnChoice(highlighted: "a", ids: [], loadedQuery: "", query: "") == nil)
        #expect(MeetingSpeakerAssignmentView.returnChoice(highlighted: "a", ids: ["a"], loadedQuery: nil, query: "") == nil)
    }

    // MARK: - Helpers

    private func makeStore() throws -> (DictationStore, URL) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-surface-states-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: root.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        return (store, root)
    }

    private func makeController() throws -> (MuesliController, DictationStore, URL) {
        let (store, root) = try makeStore()
        let configStore = makeTestConfigStore(supportDirectory: root)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: store,
            configStore: configStore
        )
        return (controller, store, root)
    }

    private func syntheticVector(axis: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[axis] = 1
        return values
    }

    /// A person learns a voice only from a print the user confirmed.
    private func teachVoice(in store: DictationStore, name: String, identifier: String, axis: Int) throws -> String {
        let meetingID = try insertMeeting(in: store, title: "Synthetic teaching meeting")
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(participantIdentifier: identifier, displayName: name, emailAddress: nil)
        )
        let personID = try #require(try store.searchMeetingPeople(query: name).first { $0.displayName == name }?.personID)
        try confirmPrint(in: store, meetingID: meetingID, personID: personID, axis: axis)
        return personID
    }

    private func confirmAnotherSample(in store: DictationStore, personID: String, axis: Int) throws {
        let meetingID = try insertMeeting(in: store, title: "Synthetic second meeting")
        try confirmPrint(in: store, meetingID: meetingID, personID: personID, axis: axis)
    }

    private func confirmPrint(in store: DictationStore, meetingID: Int64, personID: String, axis: Int) throws {
        _ = try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: "Speaker 1",
                speakerKey: "mixed:a",
                embedding: syntheticVector(axis: axis),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 20
            )
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .mixed, label: "Speaker 1", personID: personID)
    }

    private func insertMeeting(in store: DictationStore, title: String) throws -> Int64 {
        let start = Date(timeIntervalSince1970: 1_774_000_000)
        return try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(80),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: nil
        )
    }

    /// A kept recording and a time stamped transcript make a meeting a review candidate.
    private func seedReviewCandidate(in store: DictationStore, root: URL) throws {
        let recording = root.appendingPathComponent("synthetic-recording.m4a")
        try Data("synthetic audio".utf8).write(to: recording)
        let start = Date(timeIntervalSince1970: 1_774_000_000)
        _ = try store.insertMeeting(
            title: "Synthetic older meeting",
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(80),
            rawTranscript: "[00:00:01] Speaker 1: synthetic words",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recording.path
        )
    }

    /// A second connection changes the schema, so the store keeps the code path it uses in production.
    private func runSQL(_ sql: String, in store: DictationStore) throws {
        var db: OpaquePointer?
        try #require(sqlite3_open_v2(store.resolvedDatabaseURL.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK)
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
    }

    private func writeSilentRecording(seconds: Double) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("speaker-surface-silence-\(UUID().uuidString).caf")
        let format = try #require(AVAudioFormat(standardFormatWithSampleRate: 16_000, channels: 1))
        let frames = AVAudioFrameCount(16_000 * seconds)
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
        return url
    }

    /// Starts the page's own follow loop, the one its view runs, and returns once it listens.
    private func startFollowing(_ model: PeopleViewModel) async throws -> Task<Void, Never> {
        let listening = ListeningFlag()
        let task = Task { @MainActor in
            await model.followNameChanges(onListening: { listening.isSet = true })
        }
        let ready = await poll(timeout: 10) { listening.isSet }
        try #require(ready, "The follow loop never started listening")
        return task
    }

    private func poll(timeout: TimeInterval, until condition: @escaping @MainActor () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return condition()
    }
}
