// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Stop Save Failure Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliNativeApp

/// A stop whose save fails must not leave behind speaker rows the meeting never
/// kept, and a stop that saves must keep the names its summary showed.
@MainActor
@Suite("Speaker stop save failure")
struct SpeakerStopSaveFailureTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeSupportDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-stop-save-\(UUID().uuidString)", isDirectory: true)
    }

    private func makeController() throws -> (MuesliController, DictationStore) {
        let supportDirectory = makeSupportDirectory()
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        let store = DictationStore(databaseURL: supportDirectory.appendingPathComponent("muesli.db"))
        try store.migrateIfNeeded()
        let controller = MuesliController(
            runtime: RuntimePaths(
                repoRoot: FileManager.default.temporaryDirectory,
                menuIcon: nil,
                appIcon: nil,
                bundlePath: nil
            ),
            dictationStore: store,
            configStore: makeTestConfigStore(supportDirectory: supportDirectory)
        )
        return (controller, store)
    }

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    private var diarizationSegments: [TimedSpeakerSegment] {
        [
            TimedSpeakerSegment(
                speakerId: "7",
                embedding: [],
                startTimeSeconds: 0,
                endTimeSeconds: 5,
                qualityScore: 1
            ),
            TimedSpeakerSegment(
                speakerId: "3",
                embedding: [],
                startTimeSeconds: 5,
                endTimeSeconds: 10,
                qualityScore: 1
            ),
        ]
    }

    private var speechSegments: [SpeechSegment] {
        [
            SpeechSegment(start: 0.5, end: 4.5, text: "Synthetic one"),
            SpeechSegment(start: 5.5, end: 9.5, text: "Synthetic two"),
        ]
    }

    private var systemTranscript: String {
        TranscriptFormatter.merge(
            micSegments: [],
            systemSegments: speechSegments,
            diarizationSegments: diarizationSegments,
            meetingStart: meetingStart
        )
    }

    private func print(embedding: [Float]) -> SpeakerPrint {
        SpeakerPrint(embedding: embedding, speechSeconds: 12, longestStart: 0, longestEnd: 5)
    }

    private func systemRoutes(
        prints: [String: SpeakerPrint],
        relabels: [String: String] = [:]
    ) -> [SpeakerRoutePrints] {
        [SpeakerRoutePrints(route: .system, prints: prints, segments: diarizationSegments, relabels: relabels)]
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

    /// A person learns a voice only from a confirmed print, so teaching uses its
    /// own meeting and an explicit confirmation.
    private func teach(person: String, embedding: [Float], in store: DictationStore) throws -> String {
        let meetingID = try store.insertMeeting(
            title: "synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(60),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:\(person)",
            name: person
        )
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:7",
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    /// A meeting with earlier speaker rows, reopened so a new session records onto it.
    private func seedResumedMeeting(in store: DictationStore) throws -> Int64 {
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let personB = try teach(person: "person-b", embedding: basisVector(at: 5), in: store)
        let meetingID = try store.insertMeeting(
            title: "synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(60),
            rawTranscript: systemTranscript,
            formattedNotes: "earlier notes",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:7",
                embedding: basisVector(at: 5),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                speakerKey: "system:3",
                embedding: basisVector(at: 6),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personB
        )
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: personB,
                score: 0.9,
                source: .voice,
                state: .applied
            )
        )
        try store.addSpeakerRejection(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )
        _ = try store.prepareMeetingForResume(id: meetingID)
        return meetingID
    }

    /// A trigger on the meeting row makes the completed-save write fail, which is
    /// the error a stop has to survive.
    private func failSaves(_ store: DictationStore) -> OpaquePointer? {
        var db: OpaquePointer?
        guard sqlite3_open(store.resolvedDatabaseURL.path, &db) == SQLITE_OK else { return nil }
        let sql = """
        CREATE TRIGGER fail_save BEFORE UPDATE OF saved_recording_path ON meetings
        BEGIN SELECT RAISE(FAIL, 'injected save failure'); END;
        """
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            sqlite3_close(db)
            return nil
        }
        return db
    }

    private func allowSaves(_ db: OpaquePointer?) {
        guard let db else { return }
        #expect(sqlite3_exec(db, "DROP TRIGGER fail_save", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(db)
    }

    private func result(transcript: String, routes: [SpeakerRoutePrints]) -> MeetingSessionResult {
        MeetingSessionResult(
            title: "synthetic",
            originalTitle: "synthetic",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(60),
            durationSeconds: 60,
            rawTranscript: transcript,
            formattedNotes: "synthetic notes",
            retainedRecordingURL: nil,
            retainedRecordingError: nil,
            systemRecordingURL: nil,
            templateSnapshot: MeetingTemplates.auto.snapshot,
            speakerRoutePrints: routes
        )
    }

    @Test("a failed save of a resumed meeting keeps its speaker rows")
    func failedResumedSaveKeepsSpeakerRows() throws {
        let (controller, store) = try makeController()
        let meetingID = try seedResumedMeeting(in: store)
        let snapshotPrints = try store.speakerVoiceprints(meetingID: meetingID)
        let snapshotAssignments = try store.speakerAssignments(meetingID: meetingID)
        let snapshotRejections = try store.speakerRejections(meetingID: meetingID)
        let snapshotNames = try store.speakerDisplayNames(meetingID: meetingID)
        let routes = systemRoutes(prints: [
            "7": print(embedding: basisVector(at: 3)),
            "3": print(embedding: basisVector(at: 0)),
        ])

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )
        #expect(outcome.summaryTranscript.contains("person-a: Synthetic two"))

        let db = failSaves(store)
        #expect(db != nil)
        #expect(throws: (any Error).self) {
            _ = try controller.persistCompletedMeetingResult(
                result(
                    transcript: MeetingResumePolicy.combinedResumeTranscript(
                        prior: systemTranscript,
                        new: systemTranscript
                    ),
                    routes: routes
                ),
                existingMeetingID: meetingID,
                preparedRecordingSave: PreparedMeetingRecordingSave(path: nil, error: nil)
            )
        }
        allowSaves(db)
        controller.resolveLiveMeetingAfterStopFailure(id: meetingID)

        #expect(try store.meeting(id: meetingID)?.rawTranscript == systemTranscript)
        #expect(try store.meeting(id: meetingID)?.status == .completed)
        #expect(try store.speakerVoiceprints(meetingID: meetingID) == snapshotPrints)
        #expect(try store.speakerAssignments(meetingID: meetingID) == snapshotAssignments)
        #expect(try store.speakerRejections(meetingID: meetingID) == snapshotRejections)
        #expect(try store.speakerDisplayNames(meetingID: meetingID) == snapshotNames)
        let summaryInput = SpeakerNameSummaryInput.transcript(systemTranscript, meetingID: meetingID, store: store)
        #expect(!summaryInput.contains("person-a"))
    }

    @Test("a failed save of a new meeting stores no speaker rows")
    func failedNewSaveStoresNoSpeakerRows() throws {
        let (controller, store) = try makeController()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let id = try store.createLiveMeeting(title: "synthetic", calendarEventID: nil, startTime: meetingStart)
        // The failed row is kept only because it still holds the user's draft.
        try store.updateMeetingManualNotes(id: id, manualNotes: "synthetic draft")
        let routes = systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))])
        _ = SpeakerStopNaming.captureThenName(
            meetingID: id,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        let db = failSaves(store)
        #expect(db != nil)
        #expect(throws: (any Error).self) {
            _ = try controller.persistCompletedMeetingResult(
                result(transcript: systemTranscript, routes: routes),
                existingMeetingID: id,
                preparedRecordingSave: PreparedMeetingRecordingSave(path: nil, error: nil)
            )
        }
        allowSaves(db)
        controller.resolveLiveMeetingAfterStopFailure(id: id)

        #expect(try store.meeting(id: id)?.status == .failed)
        #expect(try store.speakerVoiceprints(meetingID: id).isEmpty)
        #expect(try store.speakerAssignments(meetingID: id).isEmpty)
    }

    @Test("a saved resumed meeting stores the names its summary showed")
    func savedResumedMeetingStoresSummaryNames() throws {
        let (controller, store) = try makeController()
        let meetingID = try seedResumedMeeting(in: store)
        let routes = systemRoutes(prints: [
            "7": print(embedding: basisVector(at: 3)),
            "3": print(embedding: basisVector(at: 0)),
        ])

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )
        let storedSpeaker2ID = try #require(
            try store.speakerVoiceprints(meetingID: meetingID).first { $0.speakerLabel == "Speaker 2" }?.id
        )

        _ = try controller.persistCompletedMeetingResult(
            result(
                transcript: MeetingResumePolicy.combinedResumeTranscript(
                    prior: systemTranscript,
                    new: systemTranscript
                ),
                routes: routes
            ),
            existingMeetingID: meetingID,
            preparedRecordingSave: PreparedMeetingRecordingSave(path: nil, error: nil)
        )

        #expect(SpeakerNameSummaryInput.transcript(systemTranscript, meetingID: meetingID, store: store) == outcome.summaryTranscript)
        let savedPrints = try store.speakerVoiceprints(meetingID: meetingID)
        let savedSpeaker2 = try #require(savedPrints.first { $0.speakerLabel == "Speaker 2" })
        #expect(savedSpeaker2.embedding == basisVector(at: 0))
        #expect(savedSpeaker2.id == storedSpeaker2ID)
        #expect(savedPrints.count == 2)
    }

    @Test("a resumed save keeps new prints to the labels the new session shows")
    func resumedSaveKeepsNewPrintsToSessionLabels() throws {
        let (controller, store) = try makeController()
        let meetingID = try seedResumedMeeting(in: store)
        let routes = systemRoutes(
            prints: [
                "7": print(embedding: basisVector(at: 3)),
                "3": print(embedding: basisVector(at: 0)),
            ],
            relabels: ["Speaker 1": "Speaker 3"]
        )
        // A resumed session's labels start past the earlier ones, so the one voice
        // this session heard takes a label that holds no confirmed sample.
        let sessionTranscript = "[10:05:00] Speaker 3: Synthetic later"
        let combined = MeetingResumePolicy.combinedResumeTranscript(prior: systemTranscript, new: sessionTranscript)

        let merged = result(transcript: sessionTranscript, routes: routes)
            .overriding(rawTranscript: combined, formattedNotes: "merged notes")
        #expect(merged.speakerRoutePrints.flatMap { $0.prints.keys }.sorted() == ["7"])

        let silent = result(transcript: "", routes: routes)
            .overriding(rawTranscript: systemTranscript, formattedNotes: "earlier notes")
        #expect(silent.speakerRoutePrints.isEmpty)

        _ = try controller.persistCompletedMeetingResult(
            merged,
            existingMeetingID: meetingID,
            preparedRecordingSave: PreparedMeetingRecordingSave(path: nil, error: nil)
        )

        let savedPrints = try store.speakerVoiceprints(meetingID: meetingID)
        let speaker1 = try #require(savedPrints.first { $0.speakerLabel == "Speaker 1" })
        #expect(speaker1.embedding == basisVector(at: 5))
        #expect(speaker1.confirmed)
        let speaker2 = try #require(savedPrints.first { $0.speakerLabel == "Speaker 2" })
        #expect(speaker2.embedding == basisVector(at: 6))
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 2"] == "person-b")
        let speaker3 = try #require(savedPrints.first { $0.speakerLabel == "Speaker 3" })
        #expect(speaker3.embedding == basisVector(at: 3))
        #expect(!speaker3.confirmed)
        #expect(savedPrints.count == 3)
    }
}
