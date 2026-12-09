// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Stop Naming Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import Testing
import MuesliCore
import SQLite3
@testable import MuesliNativeApp

private struct SpeakerDatabaseFailure: Error {}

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

    /// Speaker row counts of the whole database, so a read for any meeting shows
    /// up and not only a read for a row that cannot exist.
    private func speakerRowCounts(in store: DictationStore) throws -> (prints: Int, assignments: Int) {
        var connection: OpaquePointer?
        guard sqlite3_open(store.resolvedDatabaseURL.path, &connection) == SQLITE_OK else {
            throw SpeakerDatabaseFailure()
        }
        defer { sqlite3_close(connection) }
        return (
            prints: try speakerRowCount(of: "meeting_speaker_voiceprints", on: connection),
            assignments: try speakerRowCount(of: "meeting_speaker_assignments", on: connection)
        )
    }

    private func speakerRowCount(of table: String, on connection: OpaquePointer?) throws -> Int {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(connection, "SELECT COUNT(*) FROM \(table)", -1, &statement, nil) == SQLITE_OK else {
            throw SpeakerDatabaseFailure()
        }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { throw SpeakerDatabaseFailure() }
        return Int(sqlite3_column_int64(statement, 0))
    }

    /// A schema change that makes a speaker read fail leaves the state a naming pass
    /// has to survive.
    private func breakSpeakerSchema(_ statement: String, in store: DictationStore) throws {
        var connection: OpaquePointer?
        guard sqlite3_open(store.resolvedDatabaseURL.path, &connection) == SQLITE_OK else {
            throw SpeakerDatabaseFailure()
        }
        defer { sqlite3_close(connection) }
        guard sqlite3_exec(connection, statement, nil, nil, nil) == SQLITE_OK else {
            throw SpeakerDatabaseFailure()
        }
    }

    @Test("the summary input carries the name the save applies")
    func summaryInputCarriesNameTheSaveApplies() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        let routes = systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))])

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(outcome.summaryTranscript.contains("person-a: Synthetic one"))
        #expect(!outcome.summaryTranscript.contains("Speaker 1: Synthetic one"))
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)

        SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        let applied = try store.speakerAssignments(meetingID: meetingID)
            .filter { $0.state == .applied }
        #expect(applied.count == 1)
        #expect(applied.first?.speakerLabel == "Speaker 1")
        #expect(applied.first?.personID == personA)
        #expect(
            SpeakerNameSummaryInput.transcript(systemTranscript, meetingID: meetingID, store: store)
                == outcome.summaryTranscript
        )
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
        #expect(saved.isEmpty)
    }

    @Test("automatic naming off keeps Speaker N")
    func automaticNamingOffKeepsSpeakerN() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        var config = AppConfig()
        config.speakerAutoNamingEnabled = false

        let routes = systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))])
        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: config,
            store: store
        )

        #expect(outcome.summaryTranscript == systemTranscript)
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)

        SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: config,
            store: store
        )

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let suggestion = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(suggestion.state == .suggested)
    }

    @Test("a failing store keeps Speaker N")
    func failingStoreKeepsSpeakerN() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        let routes = systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))])
        // Only the person names go missing, so the pass reads the taught voice, matches a
        // name it would apply, and then fails on the read that follows.
        try breakSpeakerSchema(
            "ALTER TABLE meeting_people RENAME COLUMN display_name TO person_name_missing",
            in: store
        )
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        #expect(try store.personVoiceSamples(minimumSeconds: 0).map(\.personID) == [personA])
        #expect(throws: (any Error).self) { _ = try store.peopleWithVoices() }
        #expect(throws: (any Error).self) { _ = try store.speakerDisplayNames(meetingID: meetingID) }

        let before = try speakerRowCounts(in: store)
        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )
        let after = try speakerRowCounts(in: store)

        #expect(outcome.summaryTranscript == systemTranscript)
        #expect(after.prints == before.prints)
        #expect(after.assignments == before.assignments)
    }

    @Test("the save step does not store prints twice")
    func saveStepStoresPrintsOnce() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        let routes = systemRoutes(prints: ["7": print(embedding: basisVector(at: 0))])

        _ = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)

        let first = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )
        #expect(first.storedPrints == 1)

        SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(try store.speakerVoiceprints(meetingID: meetingID).count == 1)

        // A confirmed sample on the label is a teaching sample for its person, so a
        // capture over it must leave that sample and its person alone.
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:7",
                personID: personA,
                confirmed: true,
                embedding: basisVector(at: 2),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
        let overConfirmed = SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: basisVector(at: 3))]),
            config: AppConfig(),
            store: store
        )

        #expect(overConfirmed.storedPrints == 0)
        #expect(overConfirmed.applied == 0)
        #expect(overConfirmed.suggested == 0)
        let kept = try #require(
            try store.speakerVoiceprints(meetingID: meetingID).first { $0.speakerLabel == "Speaker 1" }
        )
        #expect(kept.confirmed)
        #expect(kept.personID == personA)
        #expect(kept.embedding == basisVector(at: 2))
    }

    @Test("the stop step writes no speaker rows")
    func stopStepWritesNoSpeakerRows() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        let routes = systemRoutes(prints: [
            "7": print(embedding: basisVector(at: 0)),
            "3": print(embedding: basisVector(at: 4)),
        ])

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(outcome.summaryTranscript.contains("person-a: Synthetic one"))
        #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        #expect(try store.speakerRejections(meetingID: meetingID).isEmpty)
    }

    @Test("a suggestion that replaces an applied name leaves the label generic")
    func suggestionReplacingAppliedNameLeavesLabelGeneric() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let personB = try teach(person: "person-b", embedding: basisVector(at: 5), in: store)
        let meetingID = try makeMeeting(in: store)
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: personB,
                score: 0.9,
                source: .voice,
                state: .applied
            )
        )
        let routes = systemRoutes(prints: ["7": print(embedding: blend(similarity: 0.55))])

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(outcome.summaryTranscript.contains("Speaker 1: Synthetic one"))
        #expect(!outcome.summaryTranscript.contains("person-b"))

        SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        #expect(
            SpeakerNameSummaryInput.transcript(systemTranscript, meetingID: meetingID, store: store)
                == outcome.summaryTranscript
        )
    }

    @Test("a suggestion on one route keeps the other route's applied name")
    func suggestionOnOneRouteKeepsOtherRoutesAppliedName() throws {
        let store = try makeStore()
        _ = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        let systemPerson = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-c",
            name: "person-c"
        )
        let mixedPerson = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:person-b",
            name: "person-b"
        )
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: systemPerson,
                score: 0.9,
                source: .voice,
                state: .applied
            )
        )
        // The mixed row is the most recent applied decision, so it is the name the label
        // already holds when the pass proposes another one.
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: "Speaker 1",
                personID: mixedPerson,
                score: 0.9,
                source: .voice,
                state: .applied
            )
        )

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: blend(similarity: 0.55))]),
            config: AppConfig(),
            store: store
        )

        #expect(outcome.summaryTranscript.contains("person-b: Synthetic one"))
        #expect(!outcome.summaryTranscript.contains("person-c: Synthetic one"))
        #expect(!outcome.summaryTranscript.contains("Speaker 1: Synthetic one"))

        // The same label holds its applied name only on the route the suggestion arrives on,
        // so no other route keeps it and the suggestion drops the name.
        let singleRouteMeetingID = try makeMeeting(in: store, title: "Single route")
        let singleRoutePerson = try makePerson(
            in: store,
            meetingID: singleRouteMeetingID,
            identifier: "contact:person-d",
            name: "person-d"
        )
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: singleRouteMeetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: singleRoutePerson,
                score: 0.9,
                source: .voice,
                state: .applied
            )
        )

        let singleRouteOutcome = SpeakerStopNaming.captureThenName(
            meetingID: singleRouteMeetingID,
            transcript: systemTranscript,
            routes: systemRoutes(prints: ["7": print(embedding: blend(similarity: 0.55))]),
            config: AppConfig(),
            store: store
        )

        #expect(singleRouteOutcome.summaryTranscript.contains("Speaker 1: Synthetic one"))
        #expect(!singleRouteOutcome.summaryTranscript.contains("person-d: Synthetic one"))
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

        // The whole database is counted, so a preview that wrote a speaker row for
        // any meeting shows up.
        let before = try speakerRowCounts(in: store)

        let preview = SpeakerStopNaming.previewTranscript(
            systemTranscript,
            routes: routes,
            config: AppConfig(),
            store: store
        )

        let after = try speakerRowCounts(in: store)
        #expect(preview.contains("person-a: Synthetic one"))
        #expect(after.prints == before.prints)
        #expect(after.assignments == before.assignments)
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

    @Test("the save leaves a confirmed sample and proposes no name on its label")
    func saveLeavesConfirmedSampleAndItsLabel() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:person-a", name: "person-a")
        // The person's only sample sits on this meeting's Speaker 1, with no lock left on the label.
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(meetingID: meetingID, route: .system, speakerLabel: "Speaker 1", speakerKey: "system:7",
                              embedding: basisVector(at: 0), modelKey: SpeakerVoiceprintModel.currentKey, speechSeconds: 12)
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        try store.clearSpeakerNames(meetingID: meetingID)
        let routes = systemRoutes(prints: ["7": print(embedding: basisVector(at: 3))])

        let outcome = SpeakerStopNaming.captureThenName(
            meetingID: meetingID, transcript: systemTranscript, routes: routes, config: AppConfig(), store: store
        )
        SpeakerIdentityCapture.capture(
            meetingID: meetingID, transcript: systemTranscript, routes: routes, config: AppConfig(), store: store
        )

        let sample = try #require(try store.speakerVoiceprints(meetingID: meetingID).first { $0.speakerLabel == "Speaker 1" })
        #expect(sample.confirmed)
        #expect(sample.embedding == basisVector(at: 0))
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        #expect(SpeakerNameSummaryInput.transcript(systemTranscript, meetingID: meetingID, store: store) == outcome.summaryTranscript)
    }
}
