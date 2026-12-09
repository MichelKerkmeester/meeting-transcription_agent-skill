// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Review Fix Store Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import SQLite3
import Testing
import MuesliCore
@testable import MuesliNativeApp

@Suite("Speaker review fixes in the store", .serialized)
struct SpeakerReviewFixStoreTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-review-fix-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(
        in store: DictationStore,
        title: String = "Speakers",
        start: Date? = nil
    ) throws -> Int64 {
        let startTime = start ?? meetingStart
        return try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: startTime,
            endTime: startTime.addingTimeInterval(120),
            rawTranscript: "",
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

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    private func insertPrint(
        in store: DictationStore,
        meetingID: Int64,
        label: String = "Speaker 1",
        key: Int = 1,
        embedding: [Float]
    ) throws {
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: label,
                speakerKey: "system:\(key)",
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
    }

    /// A person learns a voice only from a confirmed print, so teaching uses its
    /// own meeting and an explicit confirmation.
    private func teach(
        identifier: String,
        name: String,
        embedding: [Float],
        in store: DictationStore
    ) throws -> String {
        let meetingID = try makeMeeting(in: store, title: "Teaching")
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: identifier,
            name: name
        )
        try insertPrint(in: store, meetingID: meetingID, embedding: embedding)
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    private var diarizationSegments: [TimedSpeakerSegment] {
        [
            TimedSpeakerSegment(
                speakerId: "7",
                embedding: [],
                startTimeSeconds: 0,
                endTimeSeconds: 5,
                qualityScore: 1
            )
        ]
    }

    private func speakerPrint(embedding: [Float]) -> SpeakerPrint {
        SpeakerPrint(embedding: embedding, speechSeconds: 12, longestStart: 0, longestEnd: 5)
    }

    /// A trigger fails one statement from a second connection, so the store keeps
    /// the code path it uses in production.
    private func failWrites(with trigger: String, in store: DictationStore) throws {
        var db: OpaquePointer?
        try #require(
            sqlite3_open_v2(store.resolvedDatabaseURL.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK
        )
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, trigger, nil, nil, nil) == SQLITE_OK)
    }

    /// A missing table fails the one read that needs it while every other read still
    /// answers, which is the state a damaged database leaves behind.
    private func failReads(of table: String, in store: DictationStore) throws {
        try failWrites(with: "DROP TABLE \(table)", in: store)
    }

    @Test("a rejection that fails part way changes nothing")
    func rejectionFailureChangesNothing() throws {
        let store = try makeStore()
        let config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:a",
            name: "Person A"
        )
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )
        try failWrites(
            with: """
            CREATE TRIGGER forced_print_update
            BEFORE UPDATE ON meeting_speaker_voiceprints
            BEGIN SELECT RAISE(ABORT, 'forced'); END
            """,
            in: store
        )

        #expect(throws: (any Error).self) {
            try service.reject(
                meetingID: meetingID,
                route: .system,
                label: "Speaker 1",
                personID: personA
            )
        }

        let rejections = try store.speakerRejections(meetingID: meetingID)
        #expect(rejections.isEmpty)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let applied = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(applied.personID == personA)
        #expect(applied.state == .applied)
        #expect(applied.locked)
    }

    @Test("a cleared name is not put back by its own print")
    func clearedNameStaysOffAfterRerun() throws {
        let store = try makeStore()
        let config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:a",
            name: "Person A"
        )
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )
        let namesBefore = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(namesBefore["Speaker 1"] == "Person A")

        try service.clear(meetingID: meetingID, route: .system, label: "Speaker 1")
        try service.rerunMatcher(meetingID: meetingID)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(!assignments.contains { $0.speakerLabel == "Speaker 1" })
        let namesAfter = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(namesAfter.isEmpty)
    }

    @Test("a failed re-transcription plan lists confirmed names as not matched")
    func failedPlanListsConfirmedNamesAsDropped() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:a",
            name: "Person A"
        )
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )
        try failReads(of: "meeting_speaker_rejections", in: store)

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: "[00:00] Speaker 1: Synthetic one",
            routePrints: SpeakerRoutePrints(
                route: .system,
                prints: ["7": speakerPrint(embedding: basisVector(at: 0))],
                segments: diarizationSegments
            ),
            config: AppConfig(),
            store: store
        )
        #expect(prepared.step == .clearNames, "A plan that could not read the rows kept them")
        SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)

        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        let dropped = try store.droppedSpeakerNames(meetingID: meetingID)
        #expect(dropped.contains { $0.personID == personA })
        #expect(dropped.allSatisfy { $0.displayName == "Person A" })
    }

    @Test("a capture that cannot write its names stores no print")
    func failedCaptureStoresNoPrint() throws {
        let store = try makeStore()
        _ = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let meetingID = try makeMeeting(in: store)
        try failWrites(
            with: """
            CREATE TRIGGER forced_name_insert
            BEFORE INSERT ON meeting_speaker_assignments
            BEGIN SELECT RAISE(ABORT, 'forced'); END
            """,
            in: store
        )

        let result = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: "[00:00] Speaker 1: Synthetic one",
            routes: [
                SpeakerRoutePrints(
                    route: .system,
                    prints: ["7": speakerPrint(embedding: basisVector(at: 0))],
                    segments: diarizationSegments
                )
            ],
            config: AppConfig(),
            store: store
        )

        #expect(result.storedPrints == 0)
        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.isEmpty)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.isEmpty)
    }

    @Test("last heard is the meeting date")
    func lastHeardUsesMeetingDate() throws {
        let store = try makeStore()
        let pastStart = Date().addingTimeInterval(-400 * 86_400)
        let meetingID = try makeMeeting(in: store, start: pastStart)
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:a",
            name: "Person A"
        )
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )

        let voices = try store.peopleWithVoices()
        let heard = try #require(voices.first { $0.personID == personA })
        #expect(abs(heard.lastHeardAt.timeIntervalSince(pastStart)) < 86_400)
        #expect(abs(heard.lastHeardAt.timeIntervalSinceNow) > 86_400)
    }
}
