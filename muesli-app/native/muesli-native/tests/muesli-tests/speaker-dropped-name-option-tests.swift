// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Dropped Name Option Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

private let threeSpeakerTranscript = """
[00:00:00] Speaker 1: Synthetic one
[00:00:05] Speaker 2: Synthetic two
[00:00:10] Speaker 3: Synthetic three
"""

private func makeStore() throws -> DictationStore {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("muesli-speaker-dropped-name-option-\(UUID().uuidString).db")
    let store = DictationStore(databaseURL: url)
    try store.migrateIfNeeded()
    return store
}

private func makeMeeting(in store: DictationStore) throws -> Int64 {
    try store.insertMeeting(
        title: "synthetic",
        calendarEventID: nil,
        startTime: meetingStart,
        endTime: meetingStart.addingTimeInterval(120),
        rawTranscript: "",
        formattedNotes: "",
        micAudioPath: nil,
        systemAudioPath: nil
    )
}

private func makePerson(in store: DictationStore, meetingID: Int64, name: String) throws -> String {
    try store.attachMeetingParticipant(
        meetingID: meetingID,
        participant: MeetingParticipantDraft(
            participantIdentifier: "contact:\(name)",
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

private func voiceprint(
    meetingID: Int64,
    label: String,
    embedding: [Float],
    personID: String? = nil,
    confirmed: Bool = false
) -> SpeakerVoiceprint {
    SpeakerVoiceprint(
        meetingID: meetingID,
        route: .system,
        speakerLabel: label,
        speakerKey: "system:\(label)",
        personID: personID,
        confirmed: confirmed,
        embedding: embedding,
        modelKey: SpeakerVoiceprintModel.currentKey,
        speechSeconds: 12
    )
}

private struct DroppedNameFixture {
    let store: DictationStore
    let meetingID: Int64
    let suggestedPersonID: String
    let droppedPersonID: String
}

/// Two labels already carry a name and a third only proposes one, so a dropped
/// name has that single label left to take.
private func makeDroppedNameFixture() throws -> DroppedNameFixture {
    let store = try makeStore()
    let meetingID = try makeMeeting(in: store)
    let confirmedPersonID = try makePerson(in: store, meetingID: meetingID, name: "person-a")
    let voicePersonID = try makePerson(in: store, meetingID: meetingID, name: "person-b")
    let suggestedPersonID = try makePerson(in: store, meetingID: meetingID, name: "person-c")
    let droppedPersonID = try makePerson(in: store, meetingID: meetingID, name: "person-d")
    try store.replaceSpeakerRows(
        meetingID: meetingID,
        prints: [
            voiceprint(
                meetingID: meetingID,
                label: "Speaker 1",
                embedding: basisVector(at: 0),
                personID: confirmedPersonID,
                confirmed: true
            ),
            voiceprint(
                meetingID: meetingID,
                label: "Speaker 2",
                embedding: basisVector(at: 1),
                personID: voicePersonID,
                confirmed: true
            ),
            voiceprint(meetingID: meetingID, label: "Speaker 3", embedding: basisVector(at: 2)),
        ],
        assignments: [
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: confirmedPersonID,
                source: .user,
                state: .applied,
                locked: true
            ),
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: voicePersonID,
                source: .voice,
                state: .applied
            ),
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 3",
                personID: suggestedPersonID,
                source: .voice,
                state: .suggested
            ),
        ],
        rejections: [],
        droppedPersonIDs: [droppedPersonID]
    )
    return DroppedNameFixture(
        store: store,
        meetingID: meetingID,
        suggestedPersonID: suggestedPersonID,
        droppedPersonID: droppedPersonID
    )
}

@MainActor
private func makeDroppedNameModel(_ fixture: DroppedNameFixture) -> MeetingDroppedSpeakerNamesModel {
    MeetingDroppedSpeakerNamesModel(
        meetingID: fixture.meetingID,
        transcript: threeSpeakerTranscript,
        databaseURL: fixture.store.resolvedDatabaseURL
    )
}

@MainActor
private func makeSpeakerNamesModel(_ fixture: DroppedNameFixture) -> MeetingSpeakerNamesModel {
    MeetingSpeakerNamesModel(
        meetingID: fixture.meetingID,
        databaseURL: fixture.store.resolvedDatabaseURL
    )
}

@MainActor
@Suite("Speaker dropped name label options")
struct SpeakerDroppedNameOptionTests {
    @Test("A label that carries a name is not offered for a dropped name")
    func labelWithANameIsNotOffered() async throws {
        let fixture = try makeDroppedNameFixture()
        let model = makeDroppedNameModel(fixture)

        await model.reload()

        #expect(model.entries.map(\.personID) == [fixture.droppedPersonID])
        #expect(model.labelOptions == ["Speaker 3"])
    }

    @Test("Reassigning a dropped name never overwrites a name")
    func reassignKeepsTheNameALabelCarries() async throws {
        let fixture = try makeDroppedNameFixture()
        let dropped = makeDroppedNameModel(fixture)
        let names = makeSpeakerNamesModel(fixture)
        await dropped.reload()
        await names.reload()

        await dropped.reassign(personID: fixture.droppedPersonID, label: "Speaker 2", using: names)

        let storedNames = try fixture.store.speakerDisplayNames(meetingID: fixture.meetingID)
        #expect(storedNames["Speaker 2"] == "person-b")
        #expect(dropped.entries.map(\.personID) == [fixture.droppedPersonID])
    }

    @Test("A name applied after the list loaded leaves the menu")
    func nameAppliedAfterLoadIsNotReassigned() async throws {
        let fixture = try makeDroppedNameFixture()
        let dropped = makeDroppedNameModel(fixture)
        let names = makeSpeakerNamesModel(fixture)
        await dropped.reload()
        await names.reload()

        try fixture.store.confirmSpeaker(
            meetingID: fixture.meetingID,
            route: .system,
            label: "Speaker 3",
            personID: fixture.suggestedPersonID
        )

        await dropped.reassign(personID: fixture.droppedPersonID, label: "Speaker 3", using: names)

        let storedNames = try fixture.store.speakerDisplayNames(meetingID: fixture.meetingID)
        #expect(storedNames["Speaker 3"] == "person-c")
    }
}
