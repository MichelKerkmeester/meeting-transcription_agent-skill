// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Sample Removal Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("Speaker sample removal", .serialized)
struct SpeakerSampleRemovalTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-sample-removal-\(UUID().uuidString).db")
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
    ) throws -> (personID: String, meetingID: Int64) {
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
        return (personID: personID, meetingID: meetingID)
    }

    private func autoName(_ meetingID: Int64, in store: DictationStore) throws {
        let service = SpeakerAssignmentService(store: store, config: { AppConfig() })
        try service.rerunMatcher(meetingID: meetingID)
    }

    @Test("Deleting the only sample behind an automatic name removes that name")
    func deletingTheOnlySampleRemovesTheName() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try autoName(meetingID, in: store)
        let named = try store.speakerDisplayNames(meetingID: meetingID)
        try #require(named["Speaker 1"] == "Person A")

        await model.reload()
        await model.select(personID: personA.personID)
        let sample = try #require(model.samples.first { $0.meetingID == personA.meetingID })
        await model.deleteSample(id: sample.id)

        #expect(try store.speakerDisplayNames(meetingID: meetingID).isEmpty)
        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
    }

    @Test("Deleting a sample re-matches the label to the next clear voice")
    func deletingASampleRematchesToTheNextVoice() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        _ = try teach(
            identifier: "contact:b",
            name: "Person B",
            embedding: blend(similarity: 0.8),
            in: store
        )
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try autoName(meetingID, in: store)
        let named = try store.speakerDisplayNames(meetingID: meetingID)
        try #require(named["Speaker 1"] == "Person A")

        await model.reload()
        await model.select(personID: personA.personID)
        let sample = try #require(model.samples.first { $0.meetingID == personA.meetingID })
        await model.deleteSample(id: sample.id)

        let names = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(names["Speaker 1"] == "Person B")
        let rows = try store.speakerAssignments(meetingID: meetingID)
        let row = try #require(rows.first { $0.speakerLabel == "Speaker 1" })
        #expect(row.source == .voice)
        #expect(row.locked == false)
    }

    @Test("A second sample keeps the automatic name and its score follows what is left")
    func aSecondSampleKeepsTheNameAndRescores() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let first = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        _ = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: blend(similarity: 0.8),
            in: store
        )
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try autoName(meetingID, in: store)
        let named = try store.speakerDisplayNames(meetingID: meetingID)
        try #require(named["Speaker 1"] == "Person A")

        await model.reload()
        await model.select(personID: first.personID)
        #expect(model.samples.count == 2)
        let sample = try #require(model.samples.first { $0.meetingID == first.meetingID })
        await model.deleteSample(id: sample.id)

        let names = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(names["Speaker 1"] == "Person A")
        let rows = try store.speakerAssignments(meetingID: meetingID)
        let row = try #require(rows.first { $0.speakerLabel == "Speaker 1" })
        #expect(abs((row.score ?? 0) - 0.8) < 0.001)
    }

    @Test("A confirmed name survives deleting its sample")
    func aConfirmedNameSurvivesDeletingItsSample() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let confirmedMeetingID = try makeMeeting(in: store, title: "Synthetic confirmed meeting")
        try insertPrint(in: store, meetingID: confirmedMeetingID, embedding: basisVector(at: 0))
        try store.confirmSpeaker(
            meetingID: confirmedMeetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA.personID
        )
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try autoName(meetingID, in: store)

        await model.reload()
        await model.select(personID: personA.personID)
        let sample = try #require(model.samples.first { $0.meetingID == personA.meetingID })
        await model.deleteSample(id: sample.id)

        for lockedMeetingID in [personA.meetingID, confirmedMeetingID] {
            let names = try store.speakerDisplayNames(meetingID: lockedMeetingID)
            #expect(names["Speaker 1"] == "Person A")
            let rows = try store.speakerAssignments(meetingID: lockedMeetingID)
            let row = try #require(rows.first { $0.speakerLabel == "Speaker 1" })
            #expect(row.locked)
        }
        let remaining = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(remaining["Speaker 1"] == "Person A")
    }

    @Test("Forgetting a voice lets its automatic labels match the next clear voice")
    func forgettingAVoiceLetsLabelsMatchTheNextVoice() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        _ = try teach(
            identifier: "contact:b",
            name: "Person B",
            embedding: blend(similarity: 0.8),
            in: store
        )
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try autoName(meetingID, in: store)
        let named = try store.speakerDisplayNames(meetingID: meetingID)
        try #require(named["Speaker 1"] == "Person A")

        await model.reload()
        await model.select(personID: personA.personID)
        await model.forgetVoices(personID: personA.personID)

        let names = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(names["Speaker 1"] == "Person B")
    }

    @Test("Forgetting all voices removes automatic names and keeps confirmed ones")
    func forgettingAllVoicesKeepsConfirmedNames() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        try insertPrint(in: store, meetingID: meetingID, embedding: basisVector(at: 0))
        try autoName(meetingID, in: store)
        let named = try store.speakerDisplayNames(meetingID: meetingID)
        try #require(named["Speaker 1"] == "Person A")

        let confirmedMeetingID = try makeMeeting(in: store, title: "Synthetic confirmed meeting")
        try insertPrint(in: store, meetingID: confirmedMeetingID, embedding: basisVector(at: 0))
        try store.confirmSpeaker(
            meetingID: confirmedMeetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA.personID
        )

        await model.reload()
        await model.forgetAllVoices()

        #expect(try store.speakerAssignments(meetingID: meetingID).isEmpty)
        let names = try store.speakerDisplayNames(meetingID: confirmedMeetingID)
        #expect(names == ["Speaker 1": "Person A"])
        let rows = try store.speakerAssignments(meetingID: confirmedMeetingID)
        let row = try #require(rows.first { $0.speakerLabel == "Speaker 1" })
        #expect(row.locked)
    }

    @Test("Forgetting a voice keeps the names a user confirmed")
    func forgettingAVoiceKeepsConfirmedNames() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        let confirmedMeetingID = try makeMeeting(in: store, title: "Synthetic confirmed meeting")
        try insertPrint(in: store, meetingID: confirmedMeetingID, embedding: basisVector(at: 0))
        try store.confirmSpeaker(
            meetingID: confirmedMeetingID,
            route: .system,
            label: "Speaker 1",
            personID: personA.personID
        )

        await model.reload()
        await model.select(personID: personA.personID)
        await model.forgetVoices(personID: personA.personID)

        let names = try store.speakerDisplayNames(meetingID: confirmedMeetingID)
        #expect(names == ["Speaker 1": "Person A"])
        #expect(try store.voiceSamples(personID: personA.personID).isEmpty)
    }
}
