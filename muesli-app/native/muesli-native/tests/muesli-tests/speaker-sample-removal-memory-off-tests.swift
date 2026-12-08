// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Sample Removal Memory Off Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("Speaker sample removal with voice memory off", .serialized)
struct SpeakerSampleRemovalMemoryOffTests {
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

    /// The automatic pass under the default configuration, which is what names a label on its own.
    private func autoName(_ meetingID: Int64, in store: DictationStore) throws {
        try SpeakerAssignmentService(store: store, config: { AppConfig() })
            .rerunMatcher(meetingID: meetingID)
    }

    @Test("With voice memory off a deleted sample removes the person's automatic names and adds none")
    func deletedSampleRemovesAutomaticNamesWithoutVoiceMemory() async throws {
        let store = try makeStore()
        let first = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )
        // A second sample of the same voice outlives the deleted one, so a matcher run
        // still has the evidence that would put the name back.
        _ = try teach(
            identifier: "contact:a",
            name: "Person A",
            embedding: basisVector(at: 0),
            in: store
        )

        let namedMeetingID = try makeMeeting(in: store, title: "Automatic name")
        try insertPrint(in: store, meetingID: namedMeetingID, embedding: basisVector(at: 0))
        try autoName(namedMeetingID, in: store)

        let automaticRows = try store.speakerAssignments(meetingID: namedMeetingID)
        let automatic = try #require(automaticRows.first { $0.speakerLabel == "Speaker 1" })
        #expect(automatic.personID == first.personID)
        #expect(automatic.source == .voice)
        #expect(automatic.state == .applied)

        var off = AppConfig()
        off.speakerVoiceMemoryEnabled = false
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL, config: { off })
        await model.reload()
        await model.select(personID: first.personID)

        let samples = try store.voiceSamples(personID: first.personID)
        let taught = try #require(samples.first { $0.meetingID == first.meetingID })
        let sampleID = try #require(taught.id)
        await model.deleteSample(id: sampleID)

        #expect(try store.speakerAssignments(meetingID: namedMeetingID).isEmpty)
        #expect(try store.speakerDisplayNames(meetingID: namedMeetingID).isEmpty)
    }
}
