// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Dropped Name Record Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import SQLite3
import Testing
import MuesliCore
@testable import MuesliNativeApp

private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

private func makeStore() throws -> DictationStore {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("muesli-speaker-dropped-name-\(UUID().uuidString).db")
    let store = DictationStore(databaseURL: url)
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

private func speakerPrint(embedding: [Float]) -> SpeakerPrint {
    SpeakerPrint(embedding: embedding, speechSeconds: 12, longestStart: 0, longestEnd: 5)
}

/// The prints a re-transcription of the recording hands back, one per raw
/// diarization id, on the mixed route a single recording uses.
private func mixedPrints(_ embeddings: [String: [Float]]) -> SpeakerRoutePrints {
    var prints: [String: SpeakerPrint] = [:]
    for (rawID, embedding) in embeddings {
        prints[rawID] = speakerPrint(embedding: embedding)
    }
    return SpeakerRoutePrints(route: .mixed, prints: prints, segments: diarizationSegments)
}

private func systemVoiceprint(
    meetingID: Int64,
    label: String,
    embedding: [Float]
) -> SpeakerVoiceprint {
    SpeakerVoiceprint(
        meetingID: meetingID,
        route: .system,
        speakerLabel: label,
        speakerKey: "system:\(label)",
        embedding: embedding,
        modelKey: SpeakerVoiceprintModel.currentKey,
        speechSeconds: 12
    )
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

/// Reads the record from its own table, so the check does not rely on the store
/// call that writes it. A nil result means the table could not be read.
private func droppedPersonIDs(in store: DictationStore, meetingID: Int64) -> [String]? {
    var database: OpaquePointer?
    let openResult = sqlite3_open_v2(
        store.resolvedDatabaseURL.path,
        &database,
        SQLITE_OPEN_READONLY,
        nil
    )
    guard openResult == SQLITE_OK, let database else {
        return nil
    }
    defer { sqlite3_close(database) }

    var statement: OpaquePointer?
    let sql = """
        SELECT person_id FROM meeting_speaker_dropped_names
        WHERE meeting_id = ?
        ORDER BY person_id
        """
    guard sqlite3_prepare_v2(database, sql, -1, &statement, nil) == SQLITE_OK,
          let statement else {
        return nil
    }
    defer { sqlite3_finalize(statement) }

    guard sqlite3_bind_int64(statement, 1, meetingID) == SQLITE_OK else {
        return nil
    }

    var ids: [String] = []
    while sqlite3_step(statement) == SQLITE_ROW {
        guard let text = sqlite3_column_text(statement, 0) else { continue }
        ids.append(String(cString: text))
    }
    return ids
}

private struct DroppedNameMeeting {
    let store: DictationStore
    let meetingID: Int64
    let personID: String
}

/// Confirms a name on a meeting, then re-transcribes it with voices that hold
/// neither that person nor any other, so the confirmed name has no label left
/// to sit on.
private func makeDroppedNameMeeting() throws -> DroppedNameMeeting {
    let store = try makeStore()
    let personID = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
    let meetingID = try makeMeeting(in: store)
    try store.insertSpeakerVoiceprints([
        systemVoiceprint(meetingID: meetingID, label: "Speaker 1", embedding: basisVector(at: 0))
    ])
    try store.confirmSpeaker(
        meetingID: meetingID,
        route: .system,
        label: "Speaker 1",
        personID: personID
    )

    let prepared = SpeakerRetranscriptionNaming.prepare(
        meetingID: meetingID,
        transcript: systemTranscript,
        routePrints: mixedPrints(["3": basisVector(at: 4), "7": basisVector(at: 5)]),
        config: AppConfig(),
        store: store
    )
    SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)

    return DroppedNameMeeting(store: store, meetingID: meetingID, personID: personID)
}

@Suite("Speaker dropped name record", .serialized)
struct SpeakerDroppedNameRecordTests {
    @Test("a re-transcription that drops a confirmed name records it")
    func retranscriptionRecordsDroppedName() throws {
        let meeting = try makeDroppedNameMeeting()

        // Only a pass that rebuilt the rows from the new prints reaches this record,
        // so the saved rows show the old system print is gone rather than kept.
        let stored = try meeting.store.speakerVoiceprints(meetingID: meeting.meetingID)
        #expect(stored.map(\.speakerLabel).sorted() == ["Speaker 1", "Speaker 2"])
        #expect(stored.allSatisfy { $0.route == .mixed })

        let dropped = try #require(
            droppedPersonIDs(in: meeting.store, meetingID: meeting.meetingID)
        )
        #expect(dropped == [meeting.personID])
        #expect(try meeting.store.speakerDisplayNames(meetingID: meeting.meetingID).isEmpty)
    }

    @Test("assigning the dropped person to a label clears the entry and names the label")
    func assigningDroppedPersonClearsEntry() throws {
        let meeting = try makeDroppedNameMeeting()
        let beforeAssign = try #require(
            droppedPersonIDs(in: meeting.store, meetingID: meeting.meetingID)
        )
        #expect(beforeAssign == [meeting.personID])

        let service = SpeakerAssignmentService(store: meeting.store, config: { AppConfig() })
        try service.assign(
            meetingID: meeting.meetingID,
            route: .mixed,
            label: "Speaker 2",
            personID: meeting.personID
        )

        let afterAssign = try #require(
            droppedPersonIDs(in: meeting.store, meetingID: meeting.meetingID)
        )
        #expect(afterAssign.isEmpty)
        #expect(
            try meeting.store.speakerDisplayNames(meetingID: meeting.meetingID)
                == ["Speaker 2": "person-a"]
        )

        let named = try meeting.store.speakerAssignments(meetingID: meeting.meetingID)
            .first { $0.route == .mixed && $0.speakerLabel == "Speaker 2" }
        #expect(named?.locked == true)
    }
}
