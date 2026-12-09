// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Forget Merge Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import SQLite3
import Testing
@testable import MuesliCore

@Suite("Speaker forget and merge", .serialized)
struct SpeakerForgetMergeTests {
    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-forget-merge-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(in store: DictationStore, title: String = "Speakers") throws -> Int64 {
        let start = Date(timeIntervalSince1970: 1_775_000_000)
        return try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(120),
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

    /// A one-hot vector at the model dimension, because a print the matcher skips
    /// for its length is not the evidence a confirmed name teaches from.
    private func modelBasisVector() -> [Float] {
        var vector = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        vector[0] = 1
        return vector
    }

    @Test("Forgetting all voices keeps the merge journal of a confirmed name")
    func forgetAllVoicesKeepsConfirmedNameMergeJournal() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        // A shared contact key is what makes two people merge candidates.
        let personA = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:a",
            name: "Person A",
            email: "shared-contact-key"
        )
        let personB = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:b",
            name: "Person B",
            email: "shared-contact-key"
        )

        let voiceVector = modelBasisVector()
        // A captured print is the voice evidence a confirmed name teaches from.
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: voiceVector,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            ),
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        try store.mergeMeetingPeople(targetID: personB, sourceID: personA)
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 1"] == "Person B")

        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: personB,
                score: 0.6,
                source: .voice,
                state: .applied
            )
        )
        try store.addSpeakerRejection(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 3",
            personID: personB
        )

        // The seeded voices exist before forgetting, so the absence checks mean something.
        let seededPrints = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(seededPrints.count == 1)
        let seededPrint = try #require(seededPrints.first)
        #expect(seededPrint.speakerLabel == "Speaker 1")
        #expect(seededPrint.personID == personB)
        #expect(seededPrint.confirmed)
        // The whole vector survives the merge, so the print stays usable evidence.
        #expect(seededPrint.dimension == SpeakerVoiceprintModel.dimension)
        #expect(seededPrint.embedding == voiceVector)
        let thresholds = SpeakerVoiceprintMatcher.Thresholds()
        let teachingSamples = try store.personVoiceSamples(minimumSeconds: thresholds.minimumTeachSeconds)
        let outcomes = SpeakerVoiceprintMatcher.match(
            candidates: [
                SpeakerVoiceprintMatcher.Candidate(
                    label: "Speaker 9",
                    route: .system,
                    embedding: voiceVector,
                    modelKey: SpeakerVoiceprintModel.currentKey,
                    speechSeconds: 5
                ),
            ],
            people: teachingSamples,
            rejectedPersonIDsByLabel: [:],
            lockedLabels: [],
            thresholds: thresholds,
            autoNamingEnabled: false
        )
        let outcome = try #require(outcomes["Speaker 9"])
        #expect(outcome == .suggest(personID: personB, score: 1))
        #expect(try store.speakerRejections(meetingID: meetingID) == ["Speaker 3": [personB]])
        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 1": "Person B", "Speaker 2": "Person B"])
        #expect(try store.meetingPeopleMergeHistory().count == 1)

        try store.forgetAllVoices()
        #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)
        #expect(try store.speakerRejections(meetingID: meetingID).isEmpty)
        #expect(try store.speakerDisplayNames(meetingID: meetingID) == ["Speaker 1": "Person B"])
        #expect(try store.meetingPeopleMergeHistory().count == 1)

        try store.undoMeetingPeopleMerge(id: try #require(store.meetingPeopleMergeHistory().first?.id))
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 1"] == "Person A")
    }
}
