// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Stop Naming Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

@Suite("Speaker stop naming")
struct SpeakerStopNamingTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeDatabaseURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-stop-naming-\(UUID().uuidString).db")
    }

    private func makeStore() throws -> DictationStore {
        let store = DictationStore(databaseURL: makeDatabaseURL())
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore, title: String = "Speakers") throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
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

    /// A unit vector whose cosine with the first basis axis is the requested score.
    private func blend(similarity: Float) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[0] = similarity
        values[1] = (1 - similarity * similarity).squareRoot()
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

    private func systemRoutes(prints: [String: SpeakerPrint]) -> [SpeakerRoutePrints] {
        [SpeakerRoutePrints(route: .system, prints: prints, segments: diarizationSegments)]
    }

    /// A person learns a voice only from a confirmed print, so teaching uses its
    /// own meeting and an explicit confirmation.
    private func teach(person: String, embedding: [Float], in store: DictationStore) throws -> String {
        let meetingID = try makeMeeting(in: store, title: "Teaching")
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

    @Test("the summary input carries a name applied at stop")
    func summaryInputCarriesNameAppliedAtStop() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: AppConfig(),
            store: store
        )

        #expect(outcome.summaryTranscript.contains("person-a: Synthetic one"))
        #expect(!outcome.summaryTranscript.contains("Speaker 1: Synthetic one"))
        #expect(outcome.capturedRoutes)
        let applied = try store.speakerAssignments(meetingID: meetingID)
            .filter { $0.state == .applied }
        #expect(applied.count == 1)
        #expect(applied.first?.speakerLabel == "Speaker 1")
        #expect(applied.first?.personID == personA)
    }

    @Test("voice memory off keeps Speaker N")
    func voiceMemoryOffKeepsSpeakerN() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = false

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: config,
            store: store
        )

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(outcome.summaryTranscript == systemTranscript)
        #expect(outcome.capturedRoutes == false)
        #expect(saved.isEmpty)
    }

    @Test("automatic naming off keeps Speaker N")
    func automaticNamingOffKeepsSpeakerN() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        var config = AppConfig()
        config.speakerAutoNamingEnabled = false

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: config,
            store: store
        )

        #expect(outcome.summaryTranscript == systemTranscript)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let suggestion = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(suggestion.state == .suggested)
    }

    @Test("a failing store keeps Speaker N")
    func failingStoreKeepsSpeakerN() {
        // A database that never migrated has no speaker tables, so naming falls
        // back to the plain transcript.
        let store = DictationStore(databaseURL: makeDatabaseURL())

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: 1,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: AppConfig(),
            store: store
        )

        #expect(outcome.summaryTranscript == systemTranscript)
    }

    @Test("the save step does not store prints twice")
    func saveStepDoesNotStorePrintsTwice() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))]),
            config: AppConfig(),
            store: store
        )
        #expect(outcome.capturedRoutes)
        let captured = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(captured.count == 1)

        let save = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: [],
            config: AppConfig(),
            store: store
        )

        let saved = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(save == SpeakerIdentityCapture.Result.empty)
        #expect(saved.count == 1)
    }

    @Test("an import preview names a known voice")
    func importPreviewNamesKnownVoice() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let routes = [
            SpeakerRoutePrints(
                route: .mixed,
                prints: ["7": print(embedding: basisVector(at: 0))],
                segments: diarizationSegments
            )
        ]

        let preview = SpeakerStopNaming.previewTranscript(
            systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        let stored = try store.speakerVoiceprints(meetingID: 0)
        let assignments = try store.speakerAssignments(meetingID: 0)
        #expect(preview.contains("person-a: Synthetic one"))
        #expect(stored.isEmpty)
        #expect(assignments.isEmpty)
    }

    @Test("an import preview between the floors keeps Speaker N")
    func importPreviewBetweenFloorsKeepsSpeakerN() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let routes = [
            SpeakerRoutePrints(
                route: .mixed,
                prints: ["7": print(embedding: blend(similarity: 0.55))],
                segments: diarizationSegments
            )
        ]

        let preview = SpeakerStopNaming.previewTranscript(
            systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(preview == systemTranscript)
    }
}
