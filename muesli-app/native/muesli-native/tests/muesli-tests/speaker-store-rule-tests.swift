// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Store Rule Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore

@Suite("Speaker store rules", .serialized)
struct SpeakerStoreRuleTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-store-rule-\(UUID().uuidString).db")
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

    /// A person is found again by name, because attaching a participant hands
    /// back no identifier.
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

    private func voiceprint(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        embedding: [Float],
        speechSeconds: Double = 12
    ) -> SpeakerVoiceprint {
        SpeakerVoiceprint(
            meetingID: meetingID,
            route: route,
            speakerLabel: label,
            speakerKey: "\(route.rawValue):\(label)",
            embedding: embedding,
            modelKey: SpeakerVoiceprintModel.currentKey,
            speechSeconds: speechSeconds
        )
    }

    /// A reader resolves a label without its route, so a label the user confirmed
    /// on both routes carries one name while two prints teach that voice.
    private func confirmOnBothRoutes(
        in store: DictationStore,
        meetingID: Int64,
        label: String = "Speaker 1",
        personID: String
    ) throws {
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .mixed, label: label, embedding: basisVector(at: 0)),
            voiceprint(meetingID: meetingID, route: .system, label: label, embedding: basisVector(at: 1)),
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .mixed, label: label, personID: personID)
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: label, personID: personID)
    }

    /// A re-transcription that cannot place a confirmed person records the name
    /// it dropped, so the entry waits for the reader.
    private func recordDroppedNames(
        _ personIDs: [String],
        meetingID: Int64,
        in store: DictationStore
    ) throws {
        try store.replaceSpeakerRows(
            meetingID: meetingID,
            prints: [],
            assignments: [],
            rejections: [],
            droppedPersonIDs: personIDs
        )
    }

    private func droppedPeople(meetingID: Int64, in store: DictationStore) throws -> Set<String> {
        Set(try store.droppedSpeakerNames(meetingID: meetingID).map(\.personID))
    }

    private func undoLastMerge(in store: DictationStore) throws {
        let mergeID = try #require(try store.meetingPeopleMergeHistory().first?.id)
        try store.undoMeetingPeopleMerge(id: mergeID)
    }

    @Test("Clearing a name on one route clears the label on every route")
    func clearingCoversEveryRouteOfTheLabel() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try confirmOnBothRoutes(in: store, meetingID: meetingID, personID: personA)
        let seeded = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(seeded.filter { $0.confirmed }.count == 2)
        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 1"] == "Person A")

        // A confirmation keeps one row per label, so the name on another route is
        // written afterwards and must go with the label.
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .microphone,
                speakerLabel: "Speaker 1",
                personID: personA,
                score: 0.6,
                source: .voice,
                state: .applied
            )
        )

        try store.clearSpeakerName(meetingID: meetingID, route: .system, label: "Speaker 1")

        #expect(try store.speakerDisplayNames(meetingID: meetingID)["Speaker 1"] == nil)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        #expect(!assignments.contains { $0.speakerLabel == "Speaker 1" })
        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        #expect(!prints.contains { $0.speakerLabel == "Speaker 1" && $0.confirmed })
        let mixed = try #require(prints.first { $0.route == .mixed && $0.speakerLabel == "Speaker 1" })
        #expect(!mixed.confirmed)
    }

    @Test("Rejecting a person on one route withdraws the name on every route")
    func rejectingCoversEveryRouteOfTheRejectedPerson() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try confirmOnBothRoutes(in: store, meetingID: meetingID, personID: personA)

        try store.rejectSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        #expect(try store.speakerDisplayNames(meetingID: meetingID).isEmpty)
        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        let mixed = try #require(prints.first { $0.route == .mixed && $0.speakerLabel == "Speaker 1" })
        #expect(!mixed.confirmed)
        #expect(try store.speakerRejections(meetingID: meetingID) == ["Speaker 1": [personA]])
    }

    @Test("An unconfirmed capture does not overwrite a confirmed print")
    func confirmedPrintSurvivesAnUnconfirmedRewrite() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 1", embedding: basisVector(at: 0)),
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 1",
                       embedding: basisVector(at: 1), speechSeconds: 9),
        ])

        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        let row = try #require(prints.first { $0.speakerLabel == "Speaker 1" })
        #expect(row.confirmed)
        #expect(row.personID == personA)
        #expect(row.embedding == basisVector(at: 0))
    }

    @Test("An unconfirmed capture that replaces a print keeps the row's id")
    func unconfirmedCaptureThatReplacesAPrintKeepsItsRowID() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 2", embedding: basisVector(at: 2)),
        ])
        let seeded = try #require(
            try store.speakerVoiceprints(meetingID: meetingID).first { $0.speakerLabel == "Speaker 2" }
        )
        let seededID = try #require(seeded.id)

        // The refusal covers a confirmed row only, so a capture nobody confirmed is
        // replaced by the next one.
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 2",
                       embedding: basisVector(at: 3), speechSeconds: 21),
        ])

        let replaced = try #require(
            try store.speakerVoiceprints(meetingID: meetingID).first { $0.speakerLabel == "Speaker 2" }
        )
        #expect(!replaced.confirmed)
        #expect(replaced.embedding == basisVector(at: 3))
        #expect(replaced.speechSeconds == 21)
        // A merge journal and a stored sample id address this row, so a replacing
        // capture keeps it.
        #expect(replaced.id == seededID)
    }

    @Test("a refused overwrite of a confirmed print is not counted")
    func refusedOverwriteOfAConfirmedPrintIsNotCounted() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 1", embedding: basisVector(at: 0)),
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let written = try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 1",
                       embedding: basisVector(at: 1), speechSeconds: 9),
        ])

        // A refused write reports nothing stored, so a caller counting captures is not misled.
        #expect(written == 0)
        let stored = try #require(try store.speakerVoiceprints(meetingID: meetingID).first { $0.speakerLabel == "Speaker 1" })
        #expect(stored.confirmed)
        #expect(stored.personID == personA)
        #expect(stored.embedding == basisVector(at: 0))
    }

    @Test("Undoing a merge keeps a dropped name the target gained after it")
    func undoKeepsADroppedNameCreatedAfterTheMerge() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        // A shared contact key is what makes two people merge candidates.
        let source = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a",
                                    name: "Person A", email: "shared-contact-key")
        let target = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b",
                                   name: "Person B", email: "shared-contact-key")
        try recordDroppedNames([source], meetingID: meetingID, in: store)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        #expect(try droppedPeople(meetingID: meetingID, in: store) == Set([target]))

        // The user answers the name the merge moved, then a fresh pass drops the
        // target's own name, so a later entry waits under the same person.
        try store.dismissDroppedSpeakerName(meetingID: meetingID, personID: target)
        try recordDroppedNames([target], meetingID: meetingID, in: store)
        #expect(try droppedPeople(meetingID: meetingID, in: store) == Set([target]))

        try undoLastMerge(in: store)

        #expect(try droppedPeople(meetingID: meetingID, in: store) == Set([source, target]))
    }

    @Test("Forgetting a person's voices prunes the merge journal they no longer use")
    func forgettingVoicesPrunesTheMergeJournal() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        // A shared contact key is what makes two people merge candidates.
        let source = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a",
                                    name: "Person A", email: "shared-contact-key")
        let target = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b",
                                   name: "Person B", email: "shared-contact-key")
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: source,
                score: 0.6,
                source: .voice,
                state: .applied
            )
        )
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        let merged = try #require(try store.speakerAssignments(meetingID: meetingID).first { $0.speakerLabel == "Speaker 2" })
        #expect(merged.personID == target)

        try store.forgetVoices(personID: target)
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)

        // A voice match made after the merge belongs to the person who is left.
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: target,
                score: 0.6,
                source: .voice,
                state: .applied
            )
        )
        try undoLastMerge(in: store)

        let kept = try #require(try store.speakerAssignments(meetingID: meetingID).first { $0.speakerLabel == "Speaker 2" })
        #expect(kept.personID == target)
    }

    @Test("a rejection made again after a confirmation survives the merge undo")
    func rejectionMadeAgainAfterAConfirmationSurvivesTheMergeUndo() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        // A shared contact key is what makes two people merge candidates.
        let source = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a",
                                    name: "Person A", email: "shared-contact-key")
        let target = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b",
                                   name: "Person B", email: "shared-contact-key")
        try store.addSpeakerRejection(meetingID: meetingID, route: .system,
                                      label: "Speaker 2", personID: source)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        let merged = try store.speakerRejections(meetingID: meetingID)
        #expect(merged["Speaker 2"] == Set([source, target]))

        // Confirming the label takes the copied rejection back, so the rejection the
        // user records next is a decision of its own.
        try store.confirmSpeaker(meetingID: meetingID, route: .system,
                                label: "Speaker 2", personID: target)
        let afterConfirmation = try store.speakerRejections(meetingID: meetingID)
        #expect(afterConfirmation["Speaker 2"] == Set([source]))
        try store.addSpeakerRejection(meetingID: meetingID, route: .system,
                                      label: "Speaker 2", personID: target)

        try undoLastMerge(in: store)

        let undone = try store.speakerRejections(meetingID: meetingID)
        #expect(undone["Speaker 2"]?.contains(target) == true)
    }

    @Test("a rejection made again after forgetting a voice survives the merge undo")
    func rejectionMadeAgainAfterForgettingAVoiceSurvivesTheMergeUndo() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        // A shared contact key is what makes two people merge candidates.
        let source = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a",
                                    name: "Person A", email: "shared-contact-key")
        let target = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b",
                                   name: "Person B", email: "shared-contact-key")
        try store.addSpeakerRejection(meetingID: meetingID, route: .system,
                                      label: "Speaker 2", personID: source)
        try store.mergeMeetingPeople(targetID: target, sourceID: source)
        let merged = try store.speakerRejections(meetingID: meetingID)
        #expect(merged["Speaker 2"] == Set([source, target]))

        // Forgetting the person's voices drops the copied rejection together with the
        // journal entry the undo would use, so a later rejection of the label stays.
        try store.forgetVoices(personID: target)
        let afterForgetting = try store.speakerRejections(meetingID: meetingID)
        #expect(afterForgetting["Speaker 2"] == Set([source]))
        try store.addSpeakerRejection(meetingID: meetingID, route: .system,
                                      label: "Speaker 2", personID: target)

        try undoLastMerge(in: store)

        let undone = try store.speakerRejections(meetingID: meetingID)
        #expect(undone["Speaker 2"]?.contains(target) == true)
    }

    @Test("Clearing the names of a meeting keeps its rejections")
    func clearSpeakerNamesKeepsRejections() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        let personB = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b", name: "Person B")
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, route: .system, label: "Speaker 1", embedding: basisVector(at: 0)),
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        try store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personB)
        #expect(try store.speakerRejections(meetingID: meetingID) == ["Speaker 1": [personB]])

        try store.clearSpeakerNames(meetingID: meetingID)

        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        #expect(try store.speakerRejections(meetingID: meetingID) == ["Speaker 1": [personB]])
        // The print stays, because a later match still learns the voice from it.
        let stored = try #require(try store.speakerVoiceprints(meetingID: meetingID).first { $0.speakerLabel == "Speaker 1" })
        #expect(stored.route == .system)
        #expect(stored.confirmed)
        #expect(stored.embedding == basisVector(at: 0))
    }

    @Test("Removing one rejection leaves every other row in place")
    func removingOneRejectionLeavesTheOtherRows() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        let personB = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b", name: "Person B")
        try store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        try store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personB)
        try store.addSpeakerRejection(meetingID: meetingID, route: .system, label: "Speaker 2", personID: personA)
        try store.addSpeakerRejection(meetingID: meetingID, route: .mixed, label: "Speaker 1", personID: personA)

        try store.removeSpeakerRejection(meetingID: meetingID, route: .system,
                                        label: "Speaker 1", personID: personA)

        // The reader is keyed by label, so the rejection left on the other route
        // still shows under the same label.
        let rejections = try store.speakerRejections(meetingID: meetingID)
        #expect(rejections == ["Speaker 1": [personA, personB], "Speaker 2": [personA]])

        // With the other route's rejection gone too, nothing holds the first person on that label.
        try store.removeSpeakerRejection(meetingID: meetingID, route: .mixed,
                                        label: "Speaker 1", personID: personA)
        let remaining = try store.speakerRejections(meetingID: meetingID)
        #expect(remaining == ["Speaker 1": [personB], "Speaker 2": [personA]])
    }
}
