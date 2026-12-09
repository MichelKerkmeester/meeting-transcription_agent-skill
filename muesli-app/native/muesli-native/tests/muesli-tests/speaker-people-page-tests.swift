// ───────────────────────────────────────────────────────────────
// MODULE: Speaker People Page Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("Speaker People page", .serialized)
struct SpeakerPeoplePageTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-people-second-review-\(UUID().uuidString).db")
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

    private func voiceprint(
        meetingID: Int64,
        label: String,
        key: Int,
        embedding: [Float]
    ) -> SpeakerVoiceprint {
        SpeakerVoiceprint(
            meetingID: meetingID,
            route: .system,
            speakerLabel: label,
            speakerKey: "system:\(key)",
            embedding: embedding,
            modelKey: SpeakerVoiceprintModel.currentKey,
            speechSeconds: 12,
            sampleStart: 5,
            sampleEnd: 17
        )
    }

    /// A person learns a voice only from a confirmed print, so each seeded sample
    /// gets its own meeting and an explicit confirmation.
    @discardableResult
    private func seedVoice(
        person: String,
        identifier: String,
        in store: DictationStore,
        meetingTitle: String,
        embedding: [Float]
    ) throws -> String {
        let meetingID = try makeMeeting(in: store, title: meetingTitle)
        let personID = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: identifier,
            name: person
        )
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, label: "Speaker 1", key: 1, embedding: embedding)
        ])
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: .system,
            label: "Speaker 1",
            personID: personID
        )
        return personID
    }

    private func seedUnnamedVoices(count: Int, in store: DictationStore) throws {
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting")
        let prints = (1...count).map { index in
            voiceprint(
                meetingID: meetingID,
                label: "Speaker \(index)",
                key: index,
                embedding: basisVector(at: index % SpeakerVoiceprintModel.dimension)
            )
        }
        try store.insertSpeakerVoiceprints(prints)
    }

    /// A second connection installs a trigger or renames a table, so the store keeps
    /// the code path it uses in production.
    private func runSQL(_ sql: String, in store: DictationStore) throws {
        var db: OpaquePointer?
        try #require(sqlite3_open_v2(
            store.resolvedDatabaseURL.path,
            &db,
            SQLITE_OPEN_READWRITE,
            nil
        ) == SQLITE_OK)
        defer { sqlite3_close(db) }
        try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
    }

    @Test("A failed first read does not report an empty list")
    func failedFirstReadIsNotAnEmptyList() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-people-failed-read-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        // A directory cannot be opened as a database, so the first read fails.
        let databasePath = root.appendingPathComponent("voices.db", isDirectory: true)
        try FileManager.default.createDirectory(at: databasePath, withIntermediateDirectories: true)
        let model = PeopleViewModel(databaseURL: databasePath)

        await model.reload()

        #expect(model.errorMessage != nil)
        #expect(model.people.isEmpty)
        // The page shows its empty note only for a finished read, so a failure must not set one.
        #expect(!(model.hasLoaded && model.people.isEmpty))
        #expect(!model.hasLoaded)
        #expect(model.loadFailed)
    }

    @Test("A failed sample read's note goes away when another person is selected")
    func failedSampleNoteClearsOnSelectionChange() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            embedding: basisVector(at: 0)
        )
        let personB = try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            embedding: basisVector(at: 9)
        )

        await model.reload()
        #expect(model.errorMessage == nil)

        // An unreadable sample table fails that one read and leaves the rest of the page.
        try runSQL(
            "ALTER TABLE meeting_speaker_voiceprints RENAME TO meeting_speaker_voiceprints_unreadable",
            in: store
        )
        await model.select(personID: personA)

        #expect(model.errorMessage != nil)
        #expect(model.samples.isEmpty)
        #expect(model.samplesFailed)

        // A nil choice runs no sample read, so the cleared note and flag are the
        // selection reset's own work.
        await model.select(personID: nil)

        #expect(model.selectedPersonID == nil)
        #expect(model.errorMessage == nil)
        #expect(!model.samplesFailed)

        try runSQL(
            "ALTER TABLE meeting_speaker_voiceprints_unreadable RENAME TO meeting_speaker_voiceprints",
            in: store
        )
        await model.select(personID: personB)

        #expect(model.selectedPersonID == personB)
        #expect(model.samples.count == 1)
        #expect(model.errorMessage == nil)
        #expect(!model.samplesFailed)

        // No read follows a nil choice, so an emptied list can only come from the
        // reset itself.
        await model.select(personID: nil)

        #expect(model.selectedPersonID == nil)
        #expect(model.samples.isEmpty)
        #expect(!model.hasLoadedSamples)
    }

    @Test("Twenty unnamed voices are not truncated and twenty one are")
    func unnamedVoicesTruncateAboveTheLimit() async throws {
        let exactStore = try makeStore()
        try seedUnnamedVoices(count: 20, in: exactStore)
        let exactModel = PeopleViewModel(databaseURL: exactStore.resolvedDatabaseURL)

        await exactModel.reload()

        #expect(exactModel.unnamedVoices.count == 20)
        #expect(exactModel.unnamedTruncated == false)

        let overStore = try makeStore()
        try seedUnnamedVoices(count: 21, in: overStore)
        let overModel = PeopleViewModel(databaseURL: overStore.resolvedDatabaseURL)

        await overModel.reload()

        #expect(overModel.unnamedVoices.count == 20)
        #expect(overModel.unnamedTruncated)
    }

    @Test("A forget that fails returns false and keeps the selection")
    func failedForgetKeepsTheSelection() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            embedding: basisVector(at: 0)
        )
        try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            embedding: basisVector(at: 9)
        )

        await model.reload()
        await model.select(personID: personA)
        try #require(model.samples.count == 1)

        // The delete fails in the same statement the page runs, so the page meets a real error.
        try runSQL(
            """
            CREATE TRIGGER forced_voice_delete
            BEFORE DELETE ON meeting_speaker_voiceprints
            BEGIN SELECT RAISE(ABORT, 'forced'); END
            """,
            in: store
        )

        let forgotten = await model.forgetVoices(personID: personA)

        #expect(forgotten == false)
        #expect(model.selectedPersonID == personA)
        #expect(model.samples.count == 1)
        #expect(model.errorMessage != nil)
        #expect(try store.voiceSamples(personID: personA).count == 1)
    }

    @Test("A forget that fails keeps the calibration summary")
    func failedForgetKeepsTheCalibrationSummary() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            embedding: basisVector(at: 0)
        )
        try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            embedding: basisVector(at: 9)
        )

        await model.reload()
        await model.select(personID: personA)
        await model.loadCalibration(margin: 0.05)

        #expect(model.calibration != nil)

        // The delete fails inside the store, so the page meets a real write error.
        try runSQL(
            """
            CREATE TRIGGER forced_voice_delete
            BEFORE DELETE ON meeting_speaker_voiceprints
            BEGIN SELECT RAISE(ABORT, 'forced'); END
            """,
            in: store
        )

        let forgotten = await model.forgetVoices(personID: personA)

        #expect(forgotten == false)
        // A write that removed nothing still matches the samples the summary was computed from.
        #expect(model.calibration != nil)
    }

    @Test("The People destination has a sidebar symbol of its own")
    func peopleSymbolDiffersFromMeetings() {
        let people = DashboardTab.people.sidebarIcon
        let meetings = DashboardTab.meetings.sidebarIcon

        #expect(!people.isEmpty)
        #expect(!meetings.isEmpty)
        #expect(people != meetings)
        // The Meetings row draws this symbol itself and never reads the destination's icon.
        #expect(people != "person.wave.2")
        #expect(DashboardTab.people.sidebarLabel != DashboardTab.meetings.sidebarLabel)
    }
}
