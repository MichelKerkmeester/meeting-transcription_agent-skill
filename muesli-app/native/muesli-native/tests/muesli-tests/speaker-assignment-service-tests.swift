// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Assignment Service Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Speaker assignment service")
struct SpeakerAssignmentServiceTests {
    // The suite covers assignment state (none, suggested, applied) against source
    // (user, voice), lock (yes, no) and rejection (yes, no) through assign, accept,
    // reject and the automatic rerun.

    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-assignment-\(UUID().uuidString).db")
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

    /// A unit vector whose cosine with the first basis axis is the requested score.
    private func blend(similarity: Float) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[0] = similarity
        values[1] = (1 - similarity * similarity).squareRoot()
        return values
    }

    /// The print a capture pass stores for one label, so the matcher has a candidate to judge.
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

    @Test("assign applies and locks the chosen name")
    func assignAppliesAndLocks() throws {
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

        try service.assign(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let assignment = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(assignment.state == .applied)
        #expect(assignment.source == .user)
        #expect(assignment.locked)
        let names = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(names["Speaker 1"] == "Person A")
    }

    @Test("assign teaches the label's voice to the chosen person")
    func assignTeaches() throws {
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

        try service.assign(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let samples = try store.personVoiceSamples(minimumSeconds: 10)
        let taught = try #require(samples.first { $0.personID == personA })
        #expect(taught.samples.count == 1)
    }

    @Test("assign refuses a reserved label and writes nothing")
    func assignRefusesReservedLabel() throws {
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
        try insertPrint(
            in: store,
            meetingID: meetingID,
            label: "Others",
            key: 9,
            embedding: basisVector(at: 1)
        )

        #expect(throws: SpeakerAssignmentError.reservedLabel) {
            try service.assign(meetingID: meetingID, route: .system, label: "Others", personID: personA)
        }

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.isEmpty)
        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        let reserved = try #require(prints.first { $0.speakerLabel == "Others" })
        #expect(reserved.personID == nil)
        #expect(reserved.confirmed == false)
    }

    @Test("assign refuses an unnumbered label the transcript could never show named")
    func assignRefusesUnnumberedLabel() throws {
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

        #expect(throws: SpeakerAssignmentError.reservedLabel) {
            try service.assign(meetingID: meetingID, route: .microphone, label: "Local speaker", personID: personA)
        }
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)

        try service.assign(meetingID: meetingID, route: .microphone, label: "Local speaker 2", personID: personA)
        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Local speaker 2": "Person A"])
    }

    @Test("accept applies the suggestion and keeps its batch")
    func acceptAppliesSuggestion() throws {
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
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: personA,
                score: 0.7,
                source: .voice,
                state: .suggested,
                locked: false,
                batchID: "batch-1"
            )
        )

        try service.accept(meetingID: meetingID, route: .system, label: "Speaker 1")

        let acceptedRows = try store.speakerAssignments(meetingID: meetingID)
        let accepted = try #require(acceptedRows.first { $0.speakerLabel == "Speaker 1" })
        #expect(accepted.state == .applied)
        #expect(accepted.source == .user)
        #expect(accepted.locked)
        #expect(accepted.batchID == "batch-1")

        try store.deleteSpeakerRows(batchID: "batch-1")
        let remaining = try store.speakerAssignments(meetingID: meetingID)
        #expect(remaining.isEmpty)
    }

    @Test("accept without a suggestion is refused")
    func acceptWithoutSuggestionThrows() throws {
        let store = try makeStore()
        let config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        let meetingID = try makeMeeting(in: store)

        #expect(throws: SpeakerAssignmentError.noSuggestion) {
            try service.accept(meetingID: meetingID, route: .system, label: "Speaker 1")
        }

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.isEmpty)
    }

    @Test("reject removes the suggestion and remembers the rejection")
    func rejectRemovesSuggestion() throws {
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
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                personID: personA,
                score: 0.7,
                source: .voice,
                state: .suggested,
                locked: false
            )
        )

        try service.reject(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.isEmpty)
        let rejections = try store.speakerRejections(meetingID: meetingID)
        let rejected = try #require(rejections["Speaker 1"])
        #expect(rejected.contains(personA))
    }

    @Test("reject of a confirmed print stops the teaching")
    func rejectStopsTeaching() throws {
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
        try service.assign(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        try service.reject(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        let voiceprint = try #require(prints.first { $0.speakerLabel == "Speaker 1" })
        #expect(voiceprint.personID == nil)
        #expect(voiceprint.confirmed == false)
        let samples = try store.personVoiceSamples(minimumSeconds: 10)
        #expect(samples.allSatisfy { $0.personID != personA })
    }

    @Test("rerun keeps a locked row as the user set it")
    func rerunKeepsLockedRow() throws {
        let store = try makeStore()
        let config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        // Person A is taught the same vector as the label's print, so only the lock keeps Person B.
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let meetingID = try makeMeeting(in: store)
        let personB = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:b",
            name: "Person B"
        )
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        // A second label matches Person A too, so the pass has work to do beside the locked row.
        try insertPrint(
            in: store,
            meetingID: meetingID,
            label: "Speaker 2",
            key: 2,
            embedding: basisVector(at: 0)
        )
        try service.assign(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personB)

        try service.rerunMatcher(meetingID: meetingID)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let assignment = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(assignment.personID == personB)
        #expect(assignment.source == .user)
        #expect(assignment.state == .applied)
        #expect(assignment.locked)
        let named = try #require(assignments.first { $0.speakerLabel == "Speaker 2" })
        #expect(named.personID == personA)
        #expect(named.source == .voice)
        #expect(named.state == .applied)
        #expect(named.locked == false)
    }

    @Test("rerun never suggests a rejected person")
    func rerunSkipsRejectedPerson() throws {
        let store = try makeStore()
        let config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let personB = try teach(
            identifier: "contact:b",
            name: "Person B",
            embedding: blend(similarity: 0.99),
            in: store
        )
        let meetingID = try makeMeeting(in: store)
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try service.reject(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        try service.rerunMatcher(meetingID: meetingID)

        // Person A fits the print better, so only the rejection leaves Person B the name.
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.count == 1)
        #expect(assignments.allSatisfy { !($0.speakerLabel == "Speaker 1" && $0.personID == personA) })
        let named = try #require(assignments.first { $0.speakerLabel == "Speaker 1" })
        #expect(named.personID == personB)
        #expect(named.source == .voice)
    }

    @Test("rerun applies a strong match and only suggests when automatic naming is off")
    func rerunAppliesStrongAndSuggests() throws {
        let store = try makeStore()
        var config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        _ = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )

        let appliedMeetingID = try makeMeeting(in: store, title: "Strong match")
        try insertPrint(in: store, meetingID: appliedMeetingID, embedding: blend(similarity: 0.95))
        try service.rerunMatcher(meetingID: appliedMeetingID)

        let appliedRows = try store.speakerAssignments(meetingID: appliedMeetingID)
        let applied = try #require(appliedRows.first { $0.speakerLabel == "Speaker 1" })
        #expect(applied.state == .applied)
        #expect(applied.source == .voice)

        config.speakerAutoNamingEnabled = false
        let suggestedMeetingID = try makeMeeting(in: store, title: "Strong match, no auto naming")
        try insertPrint(in: store, meetingID: suggestedMeetingID, embedding: blend(similarity: 0.95))
        try service.rerunMatcher(meetingID: suggestedMeetingID)

        let suggestedRows = try store.speakerAssignments(meetingID: suggestedMeetingID)
        let suggested = try #require(suggestedRows.first { $0.speakerLabel == "Speaker 1" })
        #expect(suggested.state == .suggested)
        #expect(suggested.source == .voice)

        // A suggested name stays out of the transcript, so the meeting resolves no display name.
        let suggestedNames = try store.speakerDisplayNames(meetingID: suggestedMeetingID)
        #expect(suggestedNames.isEmpty)
    }

    @Test("rerun removes a voice name whose sample was deleted")
    func rerunRemovesNameWithoutSample() throws {
        let store = try makeStore()
        let config = AppConfig()
        let service = SpeakerAssignmentService(store: store, config: { config })
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let meetingID = try makeMeeting(in: store)
        try insertPrint(in: store, meetingID: meetingID, embedding: blend(similarity: 0.95))
        try service.rerunMatcher(meetingID: meetingID)

        let appliedRows = try store.speakerAssignments(meetingID: meetingID)
        let applied = try #require(appliedRows.first { $0.speakerLabel == "Speaker 1" })
        #expect(applied.state == .applied)
        #expect(applied.source == .voice)

        let samples = try store.voiceSamples(personID: personA)
        let sample = try #require(samples.first)
        let sampleID = try #require(sample.id)
        try store.deleteVoiceSample(id: sampleID)

        try service.rerunMatcher(meetingID: meetingID)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.isEmpty)
        let names = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(names.isEmpty)
    }

    @Test("rerun writes nothing when voice memory is off")
    func rerunWritesNothingWithoutVoiceMemory() throws {
        let store = try makeStore()
        var config = AppConfig()
        config.speakerVoiceMemoryEnabled = false
        let service = SpeakerAssignmentService(store: store, config: { config })
        _ = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let meetingID = try makeMeeting(in: store)
        try insertPrint(in: store, meetingID: meetingID, embedding: blend(similarity: 0.95))

        try service.rerunMatcher(meetingID: meetingID)

        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(assignments.isEmpty)
    }
}
