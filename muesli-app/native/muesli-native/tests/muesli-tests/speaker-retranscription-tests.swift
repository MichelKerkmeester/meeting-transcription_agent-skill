// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Retranscription Tests
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import Testing
import MuesliCore
import SQLite3
@testable import MuesliNativeApp

private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

private func makeStore() throws -> DictationStore {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("muesli-speaker-retranscription-\(UUID().uuidString).db")
    let store = DictationStore(databaseURL: url)
    try store.migrateIfNeeded()
    return store
}

private struct SpeakerDatabaseFailure: Error {}

/// Removing a speaker table leaves a store whose speaker reads fail, which is
/// the state a naming pass has to survive.
private func dropSpeakerTable(_ table: String, in store: DictationStore) throws {
    var connection: OpaquePointer?
    guard sqlite3_open(store.resolvedDatabaseURL.path, &connection) == SQLITE_OK else {
        throw SpeakerDatabaseFailure()
    }
    defer { sqlite3_close(connection) }
    guard sqlite3_exec(connection, "DROP TABLE \(table)", nil, nil, nil) == SQLITE_OK else {
        throw SpeakerDatabaseFailure()
    }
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

@Suite("Speaker retranscription remap")
struct SpeakerRetranscriptionRemapTests {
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

    /// The second pass heard the same two voices under the opposite labels.
    private var renumberedPrints: [SpeakerVoiceprint] {
        [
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
        ]
    }

    private var twoPeople: [SpeakerVoiceprintMatcher.PersonSamples] {
        [
            personSamples("person-a", embedding: basisVector(at: 0)),
            personSamples("person-b", embedding: basisVector(at: 1)),
        ]
    }

    private func makePlan(
        oldAssignments: [SpeakerAssignment] = [],
        oldPrints: [SpeakerVoiceprint] = [],
        oldRejections: [String: Set<String>] = [:],
        newPrints: [SpeakerVoiceprint],
        people: [SpeakerVoiceprintMatcher.PersonSamples],
        autoNamingEnabled: Bool = true,
        voiceMemoryEnabled: Bool = true
    ) -> SpeakerRetranscriptionRemap.Plan {
        SpeakerRetranscriptionRemap.plan(
            meetingID: meetingID,
            newPrints: newPrints,
            oldPrints: oldPrints,
            oldAssignments: oldAssignments,
            oldRejections: oldRejections,
            people: people,
            thresholds: SpeakerVoiceprintMatcher.Thresholds(),
            autoNamingEnabled: autoNamingEnabled,
            voiceMemoryEnabled: voiceMemoryEnabled,
            batchID: batchID
        )
    }

    @Test("a confirmed name follows its voice to a renumbered label")
    func confirmedNameFollowsItsVoice() {
        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: confirmedSpeakerOnePrint,
            newPrints: renumberedPrints,
            people: twoPeople
        )

        let namedA = plan.assignments.first { $0.personID == "person-a" }
        #expect(namedA?.speakerLabel == "Speaker 2")
        #expect(namedA?.source == .user)
        #expect(namedA?.state == .applied)
        #expect(namedA?.locked == true)

        let namedB = plan.assignments.first { $0.personID == "person-b" }
        #expect(namedB?.speakerLabel == "Speaker 1")
        #expect(namedB?.source == .voice)
        #expect(namedB?.state == .applied)
        #expect(namedB?.locked == false)

        #expect(plan.keptConfirmed == 1)
        #expect(plan.droppedConfirmed == 0)
        #expect(plan.droppedPersonIDs.isEmpty)

        let keptVoice = plan.prints.first { $0.speakerLabel == "Speaker 2" }
        #expect(keptVoice?.personID == "person-a")
        #expect(keptVoice?.confirmed == true)
    }

    @Test("no assignment lands on a label whose print matches a different person")
    func noAssignmentLandsOnAnotherPersonsLabel() {
        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: confirmedSpeakerOnePrint,
            newPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: basisVector(at: 1)
                )
            ],
            people: twoPeople
        )

        #expect(plan.assignments.contains { $0.personID == "person-a" } == false)
        #expect(plan.assignments.first { $0.speakerLabel == "Speaker 1" }?.personID == "person-b")
        #expect(plan.droppedConfirmed == 1)
    }

    @Test("a confirmed name between the floors becomes a suggestion")
    func confirmedNameBetweenFloorsBecomesSuggestion() {
        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: confirmedSpeakerOnePrint,
            newPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: blend(similarity: 0.55)
                )
            ],
            people: [personSamples("person-a", embedding: basisVector(at: 0))]
        )

        #expect(plan.assignments.count == 1)
        let row = plan.assignments.first
        #expect(row?.personID == "person-a")
        #expect(row?.state == .suggested)
        #expect(row?.source == .voice)
        #expect(row?.locked == false)
        #expect(plan.confirmedToSuggestion == 1)
        #expect(plan.droppedConfirmed == 0)
        #expect(plan.droppedPersonIDs.isEmpty)
    }

    @Test("an ambiguous voice drops the confirmed name")
    func ambiguousVoiceDropsConfirmedName() {
        var ambiguous = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        ambiguous[0] = 0.7071
        ambiguous[1] = 0.7071

        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: confirmedSpeakerOnePrint,
            newPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: ambiguous
                )
            ],
            people: twoPeople
        )

        #expect(plan.assignments.isEmpty)
        #expect(plan.droppedConfirmed == 1)
    }

    @Test("automatic names are recomputed, not carried by label")
    func automaticNamesAreRecomputed() {
        let plan = makePlan(
            oldAssignments: [
                SpeakerAssignment(
                    meetingID: meetingID,
                    route: .system,
                    speakerLabel: "Speaker 2",
                    personID: "person-b",
                    source: .voice,
                    state: .applied
                )
            ],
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
                    embedding: basisVector(at: 7)
                ),
            ],
            people: twoPeople
        )

        #expect(plan.assignments.count == 1)
        let row = plan.assignments.first
        #expect(row?.personID == "person-b")
        #expect(row?.speakerLabel == "Speaker 1")
        #expect(row?.state == .applied)
        #expect(plan.assignments.contains { $0.speakerLabel == "Speaker 2" } == false)
    }

    @Test("automatic naming off suggests and keeps confirmed names")
    func automaticNamingOffSuggestsAndKeepsConfirmedNames() {
        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: confirmedSpeakerOnePrint,
            newPrints: renumberedPrints,
            people: twoPeople,
            autoNamingEnabled: false
        )

        let namedA = plan.assignments.first { $0.personID == "person-a" }
        #expect(namedA?.speakerLabel == "Speaker 2")
        #expect(namedA?.locked == true)
        #expect(plan.droppedConfirmed == 0)
        #expect(plan.droppedPersonIDs.isEmpty)

        let namedB = plan.assignments.first { $0.personID == "person-b" }
        #expect(namedB?.speakerLabel == "Speaker 1")
        #expect(namedB?.state == .suggested)
    }

    @Test("a rejection follows its voice")
    func rejectionFollowsItsVoice() {
        let rejected = basisVector(at: 3)
        let plan = makePlan(
            oldPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .system,
                    label: "Speaker 2",
                    embedding: rejected
                )
            ],
            oldRejections: ["Speaker 2": ["person-a"]],
            newPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: rejected
                )
            ],
            people: [personSamples("person-a", embedding: rejected)]
        )

        #expect(
            plan.rejections == [
                SpeakerRejection(route: .mixed, speakerLabel: "Speaker 1", personID: "person-a")
            ]
        )
        #expect(plan.assignments.isEmpty)
    }

    @Test("a rejection split across two new labels stays on both")
    func rejectionSplitAcrossTwoLabelsStaysOnBoth() {
        let rejected = basisVector(at: 3)
        let plan = makePlan(
            oldPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .system,
                    label: "Speaker 2",
                    embedding: rejected
                )
            ],
            oldRejections: ["Speaker 2": ["person-a"]],
            newPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: rejected
                ),
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 2",
                    embedding: rejected
                ),
            ],
            people: [personSamples("person-a", embedding: rejected)]
        )

        #expect(
            plan.rejections.contains(
                SpeakerRejection(route: .mixed, speakerLabel: "Speaker 1", personID: "person-a")
            )
        )
        #expect(
            plan.rejections.contains(
                SpeakerRejection(route: .mixed, speakerLabel: "Speaker 2", personID: "person-a")
            )
        )
        #expect(plan.droppedRejections == 0)
        #expect(plan.assignments.contains { $0.personID == "person-a" } == false)
    }

    @Test("a rejection with no matching voice is dropped")
    func rejectionWithoutMatchingVoiceIsDropped() {
        let plan = makePlan(
            oldPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .system,
                    label: "Speaker 2",
                    embedding: basisVector(at: 9)
                )
            ],
            oldRejections: ["Speaker 2": ["person-a"]],
            newPrints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: basisVector(at: 0)
                ),
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 2",
                    embedding: basisVector(at: 1)
                ),
            ],
            people: twoPeople
        )

        #expect(plan.rejections.isEmpty)
        #expect(plan.droppedRejections == 1)
    }

    @Test("a deleted teaching sample stays deleted")
    func deletedTeachingSampleStaysDeleted() {
        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            newPrints: renumberedPrints,
            people: twoPeople
        )

        let namedA = plan.assignments.first { $0.personID == "person-a" }
        #expect(namedA?.speakerLabel == "Speaker 2")
        #expect(namedA?.locked == true)

        #expect(plan.prints.contains { $0.speakerLabel == "Speaker 2" } == false)
        let namedVoice = plan.prints.first { $0.speakerLabel == "Speaker 1" }
        #expect(namedVoice?.personID == nil)
        #expect(namedVoice?.confirmed == false)
    }

    @Test("voice memory off stores no prints")
    func voiceMemoryOffStoresNoPrints() {
        let oldPrints = confirmedSpeakerOnePrint
        let plan = makePlan(
            oldAssignments: confirmedOnSpeakerOne,
            oldPrints: oldPrints,
            newPrints: renumberedPrints,
            people: twoPeople,
            voiceMemoryEnabled: false
        )

        #expect(plan.prints.isEmpty)
        #expect(plan.droppedConfirmed == 0)
        #expect(plan.droppedPersonIDs.isEmpty)
        #expect(plan.assignments.first { $0.personID == "person-a" }?.speakerLabel == "Speaker 2")
        #expect(plan.assignments.contains { $0.personID == "person-b" } == false)
    }
}

@Suite("Speaker retranscription naming")
struct SpeakerRetranscriptionNamingTests {
    @Test("replacing a meeting's rows leaves other meetings alone")
    func replacingRowsLeavesOtherMeetingsAlone() throws {
        let store = try makeStore()
        let keptMeetingID = try makeMeeting(in: store, title: "Kept")
        let replacedMeetingID = try makeMeeting(in: store, title: "Replaced")

        try store.replaceSpeakerRows(
            meetingID: keptMeetingID,
            prints: [
                voiceprint(
                    meetingID: keptMeetingID,
                    route: .system,
                    label: "Speaker 1",
                    embedding: basisVector(at: 1)
                )
            ],
            assignments: [
                SpeakerAssignment(
                    meetingID: keptMeetingID,
                    route: .system,
                    speakerLabel: "Speaker 1",
                    personID: "person-b",
                    source: .voice,
                    state: .applied
                )
            ],
            rejections: [
                SpeakerRejection(route: .system, speakerLabel: "Speaker 1", personID: "person-a")
            ]
        )
        try store.replaceSpeakerRows(
            meetingID: replacedMeetingID,
            prints: [
                voiceprint(
                    meetingID: replacedMeetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: basisVector(at: 0)
                )
            ],
            assignments: [
                SpeakerAssignment(
                    meetingID: replacedMeetingID,
                    route: .mixed,
                    speakerLabel: "Speaker 1",
                    personID: "person-c",
                    source: .user,
                    state: .applied,
                    locked: true
                )
            ],
            rejections: [
                SpeakerRejection(route: .mixed, speakerLabel: "Speaker 1", personID: "person-d")
            ]
        )
        #expect(try store.speakerAssignments(meetingID: replacedMeetingID).map(\.personID) == ["person-c"])
        #expect(try store.speakerRejections(meetingID: replacedMeetingID) == ["Speaker 1": ["person-d"]])

        try store.replaceSpeakerRows(
            meetingID: replacedMeetingID,
            prints: [
                voiceprint(
                    meetingID: replacedMeetingID,
                    route: .mixed,
                    label: "Speaker 2",
                    embedding: basisVector(at: 2)
                )
            ],
            assignments: [],
            rejections: []
        )

        let keptPrints = try store.speakerVoiceprints(meetingID: keptMeetingID)
        #expect(keptPrints.map(\.speakerLabel) == ["Speaker 1"])
        #expect(keptPrints.first?.route == .system)
        #expect(try store.speakerAssignments(meetingID: keptMeetingID).map(\.personID) == ["person-b"])
        #expect(try store.speakerRejections(meetingID: keptMeetingID) == ["Speaker 1": ["person-a"]])

        let replacedPrints = try store.speakerVoiceprints(meetingID: replacedMeetingID)
        #expect(replacedPrints.map(\.speakerLabel) == ["Speaker 2"])
        #expect(try store.speakerAssignments(meetingID: replacedMeetingID).isEmpty)
        #expect(try store.speakerRejections(meetingID: replacedMeetingID).isEmpty)
    }

    @Test("clearing names keeps the prints")
    func clearingNamesKeepsPrints() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        try store.replaceSpeakerRows(
            meetingID: meetingID,
            prints: [
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: basisVector(at: 0),
                    personID: "person-a",
                    confirmed: true
                ),
                voiceprint(
                    meetingID: meetingID,
                    route: .mixed,
                    label: "Speaker 2",
                    embedding: basisVector(at: 1)
                ),
            ],
            assignments: [
                SpeakerAssignment(
                    meetingID: meetingID,
                    route: .mixed,
                    speakerLabel: "Speaker 1",
                    personID: "person-a",
                    source: .user,
                    state: .applied,
                    locked: true
                )
            ],
            rejections: [
                SpeakerRejection(route: .mixed, speakerLabel: "Speaker 2", personID: "person-a")
            ]
        )

        try store.clearSpeakerNames(meetingID: meetingID)

        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        // A rejection guards a print that stays, so clearing names keeps it too.
        #expect(try store.speakerRejections(meetingID: meetingID) == ["Speaker 2": ["person-a"]])
        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(prints.map(\.speakerLabel) == ["Speaker 1", "Speaker 2"])
        #expect(prints.first?.personID == "person-a")
        #expect(prints.first?.confirmed == true)

        // A plan that cannot read its rows still clears the names and keeps the prints.
        let planMeetingID = try makeMeeting(in: store, title: "Failed plan")
        try store.replaceSpeakerRows(
            meetingID: planMeetingID,
            prints: [
                voiceprint(
                    meetingID: planMeetingID,
                    route: .mixed,
                    label: "Speaker 1",
                    embedding: basisVector(at: 0),
                    personID: "person-a",
                    confirmed: true
                )
            ],
            assignments: [
                SpeakerAssignment(
                    meetingID: planMeetingID,
                    route: .mixed,
                    speakerLabel: "Speaker 1",
                    personID: "person-a",
                    source: .user,
                    state: .applied,
                    locked: true
                )
            ],
            rejections: []
        )

        try dropSpeakerTable("meeting_speaker_rejections", in: store)
        #expect(throws: (any Error).self) {
            _ = try store.speakerRejections(meetingID: planMeetingID)
        }

        let failedPlan = SpeakerRetranscriptionNaming.prepare(
            meetingID: planMeetingID,
            transcript: systemTranscript,
            routePrints: SpeakerRoutePrints(
                route: .mixed,
                prints: ["3": print(embedding: basisVector(at: 0))],
                segments: diarizationSegments
            ),
            config: AppConfig(),
            store: store
        )
        #expect(failedPlan.step == .clearNames)

        SpeakerRetranscriptionNaming.apply(failedPlan, meetingID: planMeetingID, store: store)

        #expect(try store.speakerAssignments(meetingID: planMeetingID).isEmpty)
        let planPrints = try store.speakerVoiceprints(meetingID: planMeetingID)
        #expect(planPrints.map(\.speakerLabel) == ["Speaker 1"])
        #expect(planPrints.first?.personID == "person-a")
        #expect(planPrints.first?.confirmed == true)
    }

    @Test("prepare and apply rename the meeting on its new labels")
    func prepareAndApplyRenameOnNewLabels() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(
                meetingID: meetingID,
                route: .system,
                label: "Speaker 1",
                embedding: basisVector(at: 0)
            )
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routePrints: SpeakerRoutePrints(
                route: .mixed,
                prints: [
                    "3": print(embedding: basisVector(at: 0)),
                    "7": print(embedding: basisVector(at: 5)),
                ],
                segments: diarizationSegments
            ),
            config: AppConfig(),
            store: store
        )

        #expect(prepared.summaryTranscript.contains("person-a: Synthetic two"))

        SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)

        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 2": "person-a"])
    }

    @Test("a confirm made while the summary ran is kept")
    func confirmWhileSummaryRanIsKept() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(
                meetingID: meetingID,
                route: .system,
                label: "Speaker 1",
                embedding: basisVector(at: 0)
            )
        ])

        let routePrints = SpeakerRoutePrints(
            route: .mixed,
            prints: [
                "3": print(embedding: basisVector(at: 0)),
                "7": print(embedding: basisVector(at: 5)),
            ],
            segments: diarizationSegments
        )

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routePrints: routePrints,
            config: AppConfig(),
            store: store
        )
        #expect(prepared.step != .keepRows)

        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )

        SpeakerRetranscriptionNaming.refreshAndApply(
            meetingID: meetingID,
            transcript: systemTranscript,
            routePrints: routePrints,
            config: AppConfig(),
            store: store
        )

        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 2": "person-a"])

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let named = assignments.first { $0.speakerLabel == "Speaker 2" }
        #expect(named?.personID == personA)
        #expect(named?.locked == true)
        #expect(named?.source == .user)
    }

    @Test("no route prints keeps the rows")
    func noRoutePrintsKeepsRows() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(
                meetingID: meetingID,
                route: .system,
                label: "Speaker 1",
                embedding: basisVector(at: 0)
            )
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routePrints: nil,
            config: AppConfig(),
            store: store
        )
        #expect(prepared.step == .keepRows)
        #expect(prepared.summaryTranscript == systemTranscript)

        SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.map(\.speakerLabel) == ["Speaker 1"])
        #expect(assignments.first?.personID == personA)
        #expect(assignments.first?.locked == true)
        #expect(try store.speakerVoiceprints(meetingID: meetingID).count == 1)
    }

    @Test("empty route prints keep the rows")
    func emptyRoutePrintsKeepRows() throws {
        let store = try makeStore()
        let personA = try teach(person: "person-a", embedding: basisVector(at: 0), in: store)
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(
                meetingID: meetingID,
                route: .system,
                label: "Speaker 1",
                embedding: basisVector(at: 0)
            )
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA
        )

        let prepared = SpeakerRetranscriptionNaming.prepare(
            meetingID: meetingID,
            transcript: systemTranscript,
            routePrints: SpeakerRoutePrints(route: .mixed, prints: [:], segments: []),
            config: AppConfig(),
            store: store
        )
        #expect(prepared.step == .keepRows)
        #expect(prepared.summaryTranscript == systemTranscript)

        SpeakerRetranscriptionNaming.apply(prepared, meetingID: meetingID, store: store)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.map(\.speakerLabel) == ["Speaker 1"])
        #expect(assignments.first?.personID == personA)
        #expect(assignments.first?.locked == true)
        #expect(try store.speakerVoiceprints(meetingID: meetingID).count == 1)
    }

    @Test("diarization with prints hands back the route prints")
    func diarizationWithPrintsHandsBackRoutePrints() async throws {
        let voice = print(embedding: basisVector(at: 3))
        let result = try await RecordedTranscriptDiarization.applyCapturingPrints(
            to: SpeechTranscriptionResult(
                text: "Hello Goodbye",
                segments: [
                    SpeechSegment(start: 0, end: 2, text: "Hello"),
                    SpeechSegment(start: 3, end: 5, text: "Goodbye"),
                ]
            )
        ) {
            (
                segments: [
                    TimedSpeakerSegment(
                        speakerId: "1",
                        embedding: [],
                        startTimeSeconds: 0,
                        endTimeSeconds: 2,
                        qualityScore: 1
                    ),
                    TimedSpeakerSegment(
                        speakerId: "2",
                        embedding: [],
                        startTimeSeconds: 3,
                        endTimeSeconds: 5,
                        qualityScore: 1
                    ),
                ],
                prints: ["1": voice]
            )
        }

        #expect(result.routePrints?.route == .mixed)
        #expect(result.routePrints?.prints.count == 1)
        #expect(result.outcome.transcript.contains("Speaker 1: Hello"))
    }

    @Test("a failed diarization hands back no prints")
    func failedDiarizationHandsBackNoPrints() async throws {
        let result = try await RecordedTranscriptDiarization.applyCapturingPrints(
            to: SpeechTranscriptionResult(text: "Hello Goodbye", segments: [])
        ) {
            throw DiarizerError.notInitialized
        }

        #expect(result.routePrints == nil)
        #expect(result.outcome.warning?.contains("without speaker labels") == true)
    }
}
