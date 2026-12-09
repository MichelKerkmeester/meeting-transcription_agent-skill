// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Retranscription Record Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
import MuesliCore
@testable import MuesliNativeApp

private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

private func makeStore() throws -> DictationStore {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("muesli-speaker-retranscription-record-\(UUID().uuidString).db")
    let store = DictationStore(databaseURL: url)
    try store.migrateIfNeeded()
    return store
}

private func makeMeeting(in store: DictationStore, title: String) throws -> Int64 {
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

/// Two people that share one address are the duplicates a merge resolves.
private func makePerson(
    in store: DictationStore,
    meetingID: Int64,
    email: String,
    name: String
) throws -> String {
    try store.attachMeetingParticipant(
        meetingID: meetingID,
        participant: MeetingParticipantDraft(
            participantIdentifier: "contact:\(name)",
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

private func voiceprint(
    meetingID: Int64,
    route: SpeakerAudioRoute,
    label: String,
    embedding: [Float],
    personID: String? = nil,
    confirmed: Bool = false,
    batchID: String? = nil
) -> SpeakerVoiceprint {
    SpeakerVoiceprint(
        meetingID: meetingID,
        route: route,
        speakerLabel: label,
        speakerKey: "\(route.rawValue):\(label)",
        personID: personID,
        confirmed: confirmed,
        embedding: embedding,
        modelKey: SpeakerVoiceprintModel.currentKey,
        speechSeconds: 12,
        batchID: batchID
    )
}

private func personSamples(
    _ personID: String,
    embedding: [Float]
) -> SpeakerVoiceprintMatcher.PersonSamples {
    SpeakerVoiceprintMatcher.PersonSamples(
        personID: personID,
        samples: [
            SpeakerVoiceprintMatcher.PersonSamples.Sample(
                embedding: embedding,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ]
    )
}

@MainActor
@Suite("Speaker re-transcription records", .serialized)
struct SpeakerRetranscriptionRecordTests {
    private let meetingID: Int64 = 1
    private let batchID = "batch"

    private var confirmedOnSpeakerOne: [SpeakerAssignment] {
        [
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: "person-a",
                source: .user,
                state: .applied,
                locked: true
            )
        ]
    }

    private var confirmedSpeakerOnePrint: [SpeakerVoiceprint] {
        [
            voiceprint(
                meetingID: meetingID,
                route: .system,
                label: "Speaker 1",
                embedding: basisVector(at: 0),
                personID: "person-a",
                confirmed: true
            )
        ]
    }

    private func makePlan(
        oldAssignments: [SpeakerAssignment] = [],
        oldPrints: [SpeakerVoiceprint] = [],
        oldRejections: [String: Set<String>] = [:],
        newPrints: [SpeakerVoiceprint],
        people: [SpeakerVoiceprintMatcher.PersonSamples]
    ) -> SpeakerRetranscriptionRemap.Plan {
        SpeakerRetranscriptionRemap.plan(
            meetingID: meetingID,
            newPrints: newPrints,
            oldPrints: oldPrints,
            oldAssignments: oldAssignments,
            oldRejections: oldRejections,
            people: people,
            thresholds: SpeakerVoiceprintMatcher.Thresholds(),
            autoNamingEnabled: true,
            voiceMemoryEnabled: true,
            batchID: batchID
        )
    }

    /// A dropped name is the record of a confirmed person the new pass does not hear,
    /// so the user can be told what the re-transcription took away.
    private func recordDroppedName(
        _ personID: String,
        meetingID: Int64,
        store: DictationStore
    ) throws {
        try store.replaceSpeakerRows(
            meetingID: meetingID,
            prints: [],
            assignments: [],
            rejections: [],
            droppedPersonIDs: [personID]
        )
    }

    /// A stored voice never reaches a display model, so no vector type may appear on it.
    private func expectNoVoiceData(_ value: Any) {
        #expect(!(value is [Float]))
        #expect(!(value is [[Float]]))
        #expect(!(value is Data))
        #expect(!(value is SpeakerVoiceprint))
        #expect(!(value is [SpeakerVoiceprint]))
    }

    @Test("a plan lists the confirmed people it dropped")
    func planListsDroppedPeople() {
        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: confirmedSpeakerOnePrint,
            newPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: basisVector(at: 4)
                )
            ],
            people: [personSamples("person-a", embedding: basisVector(at: 0))]
        )

        #expect(plan.droppedPersonIDs == ["person-a"])
        #expect(plan.droppedConfirmed == 1)
    }

    @Test("a plan maps each old label to the label that carries its person")
    func planMapsOldLabelsToSuccessors() {
        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: confirmedSpeakerOnePrint,
            newPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: basisVector(at: 1)
                ),
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 2",
                    embedding: basisVector(at: 0)
                ),
            ],
            people: [
                personSamples("person-a", embedding: basisVector(at: 0)),
                personSamples("person-b", embedding: basisVector(at: 1)),
            ]
        )

        #expect(plan.labelSuccessors == ["Speaker 1": "Speaker 2"])
    }

    @Test("dismissing a dropped name clears it and changes no name")
    func dismissingADroppedNameClearsIt() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "Dropped")
        let otherMeetingID = try makeMeeting(in: store, title: "Other")
        let person = try makePerson(in: store, meetingID: meetingID, email: "person-a", name: "Person A")
        let settled = try makePerson(in: store, meetingID: meetingID, email: "person-b", name: "Person B")
        // The person sits in both meetings, so each one keeps its own entry to dismiss.
        try makePerson(in: store, meetingID: otherMeetingID, email: "person-a", name: "Person A")
        try recordDroppedName(person, meetingID: meetingID, store: store)

        #expect(
            try store.droppedSpeakerNames(meetingID: meetingID)
                == [DroppedSpeakerName(personID: person, displayName: "Person A")]
        )
        #expect(try store.droppedSpeakerNames(meetingID: otherMeetingID).isEmpty)

        // A settled name beside the dropped one belongs to the same meeting, so a dismissal leaves it.
        try store.confirmSpeaker(meetingID: meetingID, route: .mixed, label: "Speaker 2", personID: settled)
        // The same person waits there, so a dismissal reaches one meeting only.
        try recordDroppedName(person, meetingID: otherMeetingID, store: store)

        try store.dismissDroppedSpeakerName(meetingID: meetingID, personID: person)

        #expect(try store.droppedSpeakerNames(meetingID: meetingID).isEmpty)
        #expect(
            try store.speakerAssignments(meetingID: meetingID)
                == [
                    SpeakerAssignment(
                        meetingID: meetingID,
                        route: .mixed,
                        speakerLabel: "Speaker 2",
                        personID: settled,
                        source: .user,
                        state: .applied,
                        locked: true
                    )
                ]
        )
        #expect(
            try store.droppedSpeakerNames(meetingID: otherMeetingID)
                == [DroppedSpeakerName(personID: person, displayName: "Person A")]
        )
    }

    @Test("a later re-transcription keeps the entry until the person is named again")
    func laterRetranscriptionKeepsTheEntryUntilNamedAgain() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "Dropped")
        let person = try makePerson(in: store, meetingID: meetingID, email: "person-a", name: "Person A")
        try recordDroppedName(person, meetingID: meetingID, store: store)

        try store.replaceSpeakerRows(
            meetingID: meetingID,
            prints: [],
            assignments: [],
            rejections: [],
            droppedPersonIDs: []
        )
        #expect(try store.droppedSpeakerNames(meetingID: meetingID).count == 1)

        try store.replaceSpeakerRows(
            meetingID: meetingID,
            prints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: basisVector(at: 0)
                )
            ],
            assignments: [
                SpeakerAssignment(
                    meetingID: meetingID,
                    route: .mixed,
                    speakerLabel: "Speaker 1",
                    personID: person,
                    source: .voice,
                    state: .applied
                )
            ],
            rejections: [],
            droppedPersonIDs: []
        )

        #expect(try store.droppedSpeakerNames(meetingID: meetingID).isEmpty)
    }

    @Test("deleting the meeting clears its dropped names and clearing meetings clears all")
    func meetingDeletionClearsDroppedNames() throws {
        let store = try makeStore()
        let firstMeetingID = try makeMeeting(in: store, title: "First")
        let secondMeetingID = try makeMeeting(in: store, title: "Second")
        let person = try makePerson(in: store, meetingID: firstMeetingID, email: "person-a", name: "Person A")
        // The person sits in both meetings, so deleting the first leaves the name resolvable.
        try makePerson(in: store, meetingID: secondMeetingID, email: "person-a", name: "Person A")
        try recordDroppedName(person, meetingID: firstMeetingID, store: store)
        try recordDroppedName(person, meetingID: secondMeetingID, store: store)

        try store.deleteMeeting(id: firstMeetingID)

        #expect(try store.droppedSpeakerNames(meetingID: firstMeetingID).isEmpty)
        #expect(try store.droppedSpeakerNames(meetingID: secondMeetingID).count == 1)

        try store.clearMeetings()

        #expect(try store.droppedSpeakerNames(meetingID: secondMeetingID).isEmpty)
    }

    @Test("a merge moves a dropped name to the merge target")
    func mergeMovesADroppedName() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "Merged")
        let source = try makePerson(
            in: store,
            meetingID: meetingID,
            email: "shared-contact-key",
            name: "Person A"
        )
        let target = try makePerson(
            in: store,
            meetingID: meetingID,
            email: "shared-contact-key",
            name: "Person B"
        )
        try recordDroppedName(source, meetingID: meetingID, store: store)

        try store.mergeMeetingPeople(targetID: target, sourceID: source)

        #expect(
            try store.droppedSpeakerNames(meetingID: meetingID)
                == [DroppedSpeakerName(personID: target, displayName: "Person B")]
        )
    }

    @Test("no voice data reaches the dropped names model")
    func noVoiceDataReachesTheModel() async throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "Dropped")
        let person = try makePerson(in: store, meetingID: meetingID, email: "person-a", name: "Person A")
        try recordDroppedName(person, meetingID: meetingID, store: store)
        // The vector is stored before the model reads, so the absence checks have a print to miss.
        try store.insertSpeakerVoiceprints([
            voiceprint(
                meetingID: meetingID,
                route: .mixed,
                label: "Speaker 1",
                embedding: [Float](repeating: 0.1, count: SpeakerVoiceprintModel.dimension)
            )
        ])

        let model = MeetingDroppedSpeakerNamesModel(
            meetingID: meetingID,
            transcript: "[00:00:00] Speaker 1: one\n[00:00:05] Speaker 2: two\n[00:00:09] You: three",
            databaseURL: store.resolvedDatabaseURL
        )
        await model.reload()

        #expect(model.entries.count == 1)
        #expect(model.labelOptions == ["Speaker 1", "Speaker 2"])

        let entry = try #require(model.entries.first)
        #expect(Mirror(reflecting: entry).children.map { $0.label } == ["personID", "displayName"])

        for child in Mirror(reflecting: model).children {
            expectNoVoiceData(child.value)
        }
        for row in model.entries {
            for child in Mirror(reflecting: row).children {
                expectNoVoiceData(child.value)
            }
        }
    }

    @Test("a plan follows no old label whose voice is far from the new one")
    func planFollowsNoFarOrMissingVoice() {
        // The person's samples hold both voices, so the matcher keeps them on the new label.
        let samples = SpeakerVoiceprintMatcher.PersonSamples(personID: "person-a", samples: [
            .init(embedding: basisVector(at: 0), modelKey: SpeakerVoiceprintModel.currentKey, speechSeconds: 12),
            .init(embedding: basisVector(at: 1), modelKey: SpeakerVoiceprintModel.currentKey, speechSeconds: 12),
        ])
        let newPrints = [voiceprint(meetingID: meetingID, route: .mixed, label: "Speaker 3", embedding: basisVector(at: 1))]

        let far = makePlan(oldAssignments: confirmedOnSpeakerOne, oldPrints: confirmedSpeakerOnePrint,
                           newPrints: newPrints, people: [samples])
        #expect(far.keptConfirmed == 1)
        #expect(far.labelSuccessors.isEmpty)

        // The old label's print holds a voice the new pass never carries.
        // Nothing follows that label, and the person it confirmed is dropped.
        let absentPrint = voiceprint(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            embedding: basisVector(at: 3),
            personID: "person-a",
            confirmed: true
        )
        let missing = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: [absentPrint],
            newPrints: newPrints,
            people: [personSamples("person-a", embedding: basisVector(at: 0))]
        )
        #expect(missing.keptConfirmed == 0)
        #expect(missing.labelSuccessors.isEmpty)
        #expect(missing.droppedPersonIDs == ["person-a"])
        #expect(missing.droppedConfirmed == 1)
    }

    @Test("a merge target already named in the meeting is not listed as unmatched")
    func mergeTargetNamedInMeetingIsNotListed() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "Merged named")
        let source = try makePerson(in: store, meetingID: meetingID, email: "shared-contact-key", name: "Person A")
        let target = try makePerson(in: store, meetingID: meetingID, email: "shared-contact-key", name: "Person B")
        try recordDroppedName(source, meetingID: meetingID, store: store)
        try store.confirmSpeaker(meetingID: meetingID, route: .mixed, label: "Speaker 3", personID: target)

        try store.mergeMeetingPeople(targetID: target, sourceID: source)

        #expect(try store.droppedSpeakerNames(meetingID: meetingID).isEmpty)
        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 3": "Person B"])
    }

    @Test("reassign through another meeting's names model writes nothing")
    func reassignThroughAnotherMeetingsModelWritesNothing() async throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store, title: "Dropped")
        let otherMeetingID = try makeMeeting(in: store, title: "Other")
        let person = try makePerson(in: store, meetingID: meetingID, email: "person-a", name: "Person A")
        try recordDroppedName(person, meetingID: meetingID, store: store)
        let dropped = MeetingDroppedSpeakerNamesModel(
            meetingID: meetingID,
            transcript: "[00:00:00] Speaker 1: one",
            databaseURL: store.resolvedDatabaseURL
        )
        await dropped.reload()
        let otherNames = MeetingSpeakerNamesModel(meetingID: otherMeetingID, databaseURL: store.resolvedDatabaseURL)

        await dropped.reassign(personID: person, label: "Speaker 1", using: otherNames)

        #expect(try store.speakerAssignments(meetingID: otherMeetingID).isEmpty)
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        #expect(try store.droppedSpeakerNames(meetingID: meetingID).count == 1)

        // The meeting's own names model is the one this list may hand a label through.
        let names = MeetingSpeakerNamesModel(meetingID: meetingID, databaseURL: store.resolvedDatabaseURL)
        await names.reload()
        await dropped.reassign(personID: person, label: "Speaker 1", using: names)

        #expect(
            try store.speakerAssignments(meetingID: meetingID)
                == [
                    SpeakerAssignment(
                        meetingID: meetingID,
                        route: .system,
                        speakerLabel: "Speaker 1",
                        personID: person,
                        source: .user,
                        state: .applied,
                        locked: true
                    )
                ]
        )
        #expect(dropped.entries.isEmpty)
    }
}
