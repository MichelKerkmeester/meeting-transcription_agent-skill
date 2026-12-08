// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Merge Retranscription Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

private func makeStore() throws -> DictationStore {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("muesli-speaker-merge-retranscription-\(UUID().uuidString).db")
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
    name: String,
    email: String? = nil
) throws -> String {
    try store.attachMeetingParticipant(
        meetingID: meetingID,
        participant: MeetingParticipantDraft(
            participantIdentifier: identifier,
            displayName: name,
            emailAddress: email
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

/// Raw id 7 speaks first, so the transcript shows it as Speaker 1 and id 3 as Speaker 2.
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

private func mixedPrints(_ byKey: [String: [Float]]) -> SpeakerRoutePrints {
    SpeakerRoutePrints(
        route: .mixed,
        prints: byKey.mapValues { print(embedding: $0) },
        segments: diarizationSegments
    )
}

@Suite("Speaker merge undo after re-transcription", .serialized)
struct SpeakerMergeRetranscriptionTests {
    @Test("a merge undo after a re-transcription returns the person's rows")
    func mergeUndoAfterRetranscriptionReturnsThePersonsRows() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        // A shared contact key is what makes two people merge candidates.
        let source = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:a",
            name: "Person A",
            email: "shared-contact-key"
        )
        let target = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:b",
            name: "Person B",
            email: "shared-contact-key"
        )
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:7",
                embedding: basisVector(at: 0),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: source
        )
        try store.mergeMeetingPeople(targetID: target, sourceID: source)

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routePrints: mixedPrints(["3": basisVector(at: 0), "7": basisVector(at: 5)]),
            config: AppConfig(),
            store: store
        )
        SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)
        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 2": "Person B"])

        let merges = try store.meetingPeopleMergeHistory()
        let mergeID = try #require(merges.first?.id)
        try store.undoMeetingPeopleMerge(id: mergeID)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let assignment = try #require(assignments.first { $0.speakerLabel == "Speaker 2" })
        #expect(assignment.personID == source)

        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        let voiceprint = try #require(prints.first { $0.speakerLabel == "Speaker 2" })
        #expect(voiceprint.personID == source)
        #expect(voiceprint.confirmed == true)

        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 2": "Person A"])
    }

    @Test("a label reused by another voice keeps its person after the undo")
    func labelReusedByAnotherVoiceKeepsItsPerson() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        // A shared contact key is what makes two people merge candidates.
        let source = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:a",
            name: "Person A",
            email: "shared-contact-key"
        )
        let target = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:b",
            name: "Person B",
            email: "shared-contact-key"
        )
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: "Speaker 1",
                speakerKey: "mixed:7",
                embedding: basisVector(at: 0),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: "Speaker 2",
                speakerKey: "mixed:3",
                embedding: basisVector(at: 1),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .mixed,
            label: "Speaker 1",
            personID: source
        )
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .mixed,
            label: "Speaker 2",
            personID: target
        )
        try store.mergeMeetingPeople(targetID: target, sourceID: source)

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routePrints: mixedPrints(["7": basisVector(at: 1), "3": basisVector(at: 0)]),
            config: AppConfig(),
            store: store
        )
        SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)

        let renamed = try store.speakerAssignments(meetingID: meetingID)
        let targetRow = try #require(renamed.first { $0.speakerLabel == "Speaker 1" })
        #expect(targetRow.personID == target)

        let merges = try store.meetingPeopleMergeHistory()
        let mergeID = try #require(merges.first?.id)
        try store.undoMeetingPeopleMerge(id: mergeID)

        let kept = try store.speakerAssignments(meetingID: meetingID)
        let keptRow = try #require(kept.first { $0.speakerLabel == "Speaker 1" })
        #expect(keptRow.personID == target)
        #expect(keptRow.locked == true)
    }
}
