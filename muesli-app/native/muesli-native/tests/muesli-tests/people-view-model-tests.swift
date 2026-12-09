// ───────────────────────────────────────────────────────────────
// MODULE: People View Model Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

@MainActor
@Suite("People view model", .serialized)
struct PeopleViewModelTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-people-view-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(
        in store: DictationStore,
        title: String,
        recordingPath: String? = nil
    ) throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: "",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil,
            savedRecordingPath: recordingPath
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

    /// A print whose cosine with one basis direction equals `similarity`, so a person's
    /// second meeting is close to the first without being a copy of it.
    private func leaningVector(on index: Int, similarity: Float, spreadTo other: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = similarity
        values[other] = (1 - similarity * similarity).squareRoot()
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
        recordingPath: String? = nil,
        labels: [String],
        embedding: [Float]
    ) throws -> (personID: String, meetingID: Int64) {
        let meetingID = try makeMeeting(in: store, title: meetingTitle, recordingPath: recordingPath)
        let personID = try makePerson(in: store, meetingID: meetingID, identifier: identifier, name: person)
        let prints = labels.enumerated().map { pair in
            voiceprint(meetingID: meetingID, label: pair.element, key: pair.offset + 1, embedding: embedding)
        }
        try store.insertSpeakerVoiceprints(prints)
        for label in labels {
            try store.confirmSpeaker(
                meetingID: meetingID,
                route: .system,
                label: label,
                personID: personID
            )
        }
        return (personID, meetingID)
    }

    /// The person the matcher answers for one voice direction, so a deleted sample can be
    /// checked without a transcript or a meeting of its own.
    private func matchedPerson(
        for embedding: [Float],
        in store: DictationStore
    ) throws -> String? {
        let thresholds = SpeakerVoiceprintMatcher.Thresholds()
        let outcomes = SpeakerVoiceprintMatcher.match(
            candidates: [
                SpeakerVoiceprintMatcher.Candidate(
                    label: "Speaker 1",
                    route: .system,
                    embedding: embedding,
                    modelKey: SpeakerVoiceprintModel.currentKey,
                    speechSeconds: 12
                )
            ],
            people: try store.personVoiceSamples(minimumSeconds: thresholds.minimumTeachSeconds),
            rejectedPersonIDsByLabel: [:],
            lockedLabels: [],
            thresholds: thresholds,
            autoNamingEnabled: true
        )
        guard let outcome = outcomes["Speaker 1"] else { return nil }
        switch outcome {
        case let .suggest(personID, _), let .auto(personID, _):
            return personID
        case .none:
            return nil
        }
    }

    @Test("Lists people with voices and their samples")
    func listsPeopleWithVoices() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let personA = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            recordingPath: "/tmp/synthetic-recording-a.m4a",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 0)
        ).personID
        try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 0)
        )
        try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 3",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 9)
        )

        await model.reload()

        #expect(model.hasLoaded)
        #expect(model.errorMessage == nil)
        #expect(model.people.map(\.displayName) == ["Person A", "Person B"])
        #expect(model.people.first?.sampleCount == 2)

        await model.select(personID: personA)

        #expect(model.selectedPersonID == personA)
        #expect(model.selectedPerson?.displayName == "Person A")
        #expect(model.samples.count == 2)
        #expect(model.samples.allSatisfy { $0.speakerLabel == "Speaker 1" })
        #expect(model.samples.allSatisfy { $0.sampleStart == 5 && $0.sampleEnd == 17 })
        #expect(Set(model.samples.map(\.meetingTitle)) == Set(["Synthetic meeting 1", "Synthetic meeting 2"]))
        let recorded = try #require(model.samples.first { $0.meetingTitle == "Synthetic meeting 1" })
        #expect(recorded.recordingURL?.path == "/tmp/synthetic-recording-a.m4a")
        let unrecorded = try #require(model.samples.first { $0.meetingTitle == "Synthetic meeting 2" })
        #expect(unrecorded.recordingURL == nil)

        await model.select(personID: nil)

        #expect(model.samples.isEmpty)
    }

    @Test("An unnamed voice is listed with its meeting")
    func unnamedVoiceIsListed() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let meetingID = try makeMeeting(in: store, title: "Synthetic meeting 3")
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: meetingID, label: "Speaker 2", key: 2, embedding: basisVector(at: 3))
        ])

        await model.reload()

        #expect(model.people.isEmpty)
        #expect(model.unnamedVoices.count == 1)
        let row = try #require(model.unnamedVoices.first)
        #expect(row.speakerLabel == "Speaker 2")
        #expect(row.meetingID == meetingID)
        #expect(row.meetingTitle == "Synthetic meeting 3")
    }

    @Test("Deleting a sample removes it from the page and from matching")
    func deletingSampleRemovesItEverywhere() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let firstDirection = basisVector(at: 0)
        let secondDirection = basisVector(at: 3)
        let thirdDirection = basisVector(at: 7)
        let personA = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            labels: ["Speaker 1"],
            embedding: firstDirection
        ).personID
        try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            labels: ["Speaker 1"],
            embedding: secondDirection
        )
        try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 3",
            labels: ["Speaker 1"],
            embedding: thirdDirection
        )
        // A label only the automatic pass names, so the deleted voice has a name to lose.
        let matchedMeetingID = try makeMeeting(in: store, title: "Synthetic meeting 4")
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: matchedMeetingID, label: "Speaker 4", key: 4, embedding: firstDirection)
        ])
        let service = SpeakerAssignmentService(store: store, config: { AppConfig() })
        try service.rerunMatcher(meetingID: matchedMeetingID)

        #expect(try store.speakerDisplayNames(meetingID: matchedMeetingID) == ["Speaker 4": "Person A"])
        #expect(try matchedPerson(for: firstDirection, in: store) == personA)
        #expect(try matchedPerson(for: secondDirection, in: store) == personA)

        await model.reload()
        await model.select(personID: personA)
        #expect(model.samples.count == 3)
        let doomed = try #require(model.samples.first { $0.meetingTitle == "Synthetic meeting 1" })

        await model.deleteSample(id: doomed.id)

        #expect(model.samples.count == 2)
        #expect(!model.samples.contains { $0.id == doomed.id })
        #expect(model.people.first?.sampleCount == 2)
        #expect(try matchedPerson(for: firstDirection, in: store) == nil)
        #expect(try matchedPerson(for: secondDirection, in: store) == personA)
        #expect(try matchedPerson(for: thirdDirection, in: store) == personA)
        #expect(try store.speakerDisplayNames(meetingID: matchedMeetingID).isEmpty)
        #expect(try store.speakerAssignments(meetingID: matchedMeetingID).isEmpty)
        let taught = try store.personVoiceSamples(minimumSeconds: 0)
        #expect(taught.count == 1)
        #expect(taught.first?.samples.count == 2)
    }

    @Test("Forgetting a voice clears that person only")
    func forgettingVoiceClearsOnePerson() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let a = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 0)
        )
        let b = try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 9)
        )

        await model.reload()
        await model.select(personID: a.personID)
        #expect(model.samples.count == 1)

        await model.forgetVoices(personID: a.personID)

        #expect(model.selectedPersonID == nil)
        #expect(model.samples.isEmpty)
        #expect(model.people.map(\.displayName) == ["Person B"])
        #expect(try store.voiceSamples(personID: a.personID).isEmpty)
        #expect(try store.speakerDisplayNames(meetingID: a.meetingID) == ["Speaker 1": "Person A"])
        #expect(try store.voiceSamples(personID: b.personID).count == 1)
    }

    @Test("Forgetting all voices empties the page")
    func forgettingAllVoicesEmptiesPage() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        let a = try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 0)
        )
        let b = try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 9)
        )
        let unnamedMeeting = try makeMeeting(in: store, title: "Synthetic meeting 3")
        try store.insertSpeakerVoiceprints([
            voiceprint(meetingID: unnamedMeeting, label: "Speaker 2", key: 2, embedding: basisVector(at: 4))
        ])

        await model.reload()
        await model.loadCalibration(margin: 0.05)
        await model.select(personID: a.personID)
        #expect(model.calibration != nil)
        #expect(model.unnamedVoices.count == 1)

        await model.forgetAllVoices()

        #expect(model.people.isEmpty)
        #expect(model.unnamedVoices.isEmpty)
        #expect(model.calibration == nil)
        #expect(model.selectedPersonID == nil)
        for meetingID in [a.meetingID, b.meetingID, unnamedMeeting] {
            #expect(try store.speakerVoiceprints(meetingID: meetingID).isEmpty)
        }
    }

    @Test("Calibration reports counts without names")
    func calibrationReportsCountsWithoutNames() async throws {
        let store = try makeStore()
        let model = PeopleViewModel(databaseURL: store.resolvedDatabaseURL)
        // A person's second meeting leans toward the first without repeating it, so the
        // counts follow from how each held-out meeting scores against the other meetings.
        let secondMeetingSimilarity: Float = 0.56
        try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 1",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 0)
        )
        try seedVoice(
            person: "Person A",
            identifier: "contact:a",
            in: store,
            meetingTitle: "Synthetic meeting 2",
            labels: ["Speaker 1"],
            embedding: leaningVector(on: 0, similarity: secondMeetingSimilarity, spreadTo: 1)
        )
        try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 3",
            labels: ["Speaker 1"],
            embedding: basisVector(at: 9)
        )
        try seedVoice(
            person: "Person B",
            identifier: "contact:b",
            in: store,
            meetingTitle: "Synthetic meeting 4",
            labels: ["Speaker 1"],
            embedding: leaningVector(on: 9, similarity: secondMeetingSimilarity, spreadTo: 10)
        )

        await model.loadCalibration(margin: 0.05)

        let summary = try #require(model.calibration)
        #expect(summary.sampleCount == 4)
        #expect(summary.meetingCount == 4)
        #expect(summary.rows.count == PeopleViewModel.calibrationSteps.count)
        #expect(summary.rows.allSatisfy { $0.total == 4 })
        #expect(summary.rows.allSatisfy { $0.wrong == 0 })
        let looseRows = summary.rows.filter { $0.threshold <= secondMeetingSimilarity }
        let strictRows = summary.rows.filter { $0.threshold >= 0.60 }
        #expect(looseRows.count == 4)
        #expect(strictRows.count == 4)
        for row in looseRows {
            #expect(row.right == 4)
            #expect(row.unnamed == 0)
        }
        for row in strictRows {
            #expect(row.right == 0)
            #expect(row.unnamed == 4)
        }
        let described = String(describing: model.calibration)
        #expect(!described.contains("Person A"))
        #expect(!described.contains("Person B"))
    }

    @Test("Each header switch writes the same config field as Settings")
    func headerSwitchesWriteSettingsFields() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("people-switches-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let database = DictationStore(databaseURL: root.appendingPathComponent("people-switches.db"))
        try database.migrateIfNeeded()
        let configStore = makeTestConfigStore(supportDirectory: root)
        configStore.save(AppConfig())
        let controller = MuesliController(
            runtime: RuntimePaths(repoRoot: root, menuIcon: nil, appIcon: nil, bundlePath: nil),
            dictationStore: database, configStore: configStore)

        let fields: [(String, WritableKeyPath<AppConfig, Bool>)] = [
            ("speaker_voice_memory", \.speakerVoiceMemoryEnabled),
            ("speaker_auto_naming", \.speakerAutoNamingEnabled),
            ("speaker_live_names", \.speakerLiveNamesEnabled),
        ]
        #expect(PeopleViewModel.switches.map(\.id) == fields.map { $0.0 })

        let definitions = controller.settingsDefinitions()
        for item in PeopleViewModel.switches {
            let definition = try #require(definitions.first { $0.id == item.id })
            #expect(definition.label == item.label)
            #expect(definition.read(controller.config) == "on")
        }

        for item in PeopleViewModel.switches {
            let field = try #require(fields.first { $0.0 == item.id }?.1)
            let definition = try #require(definitions.first { $0.id == item.id })

            try await controller.applySetting(item.id, value: "off")

            #expect(controller.config[keyPath: field] == false)
            #expect(configStore.load()[keyPath: field] == false)
            #expect(definition.read(controller.config) == "off")
            for other in fields where other.0 != item.id {
                #expect(controller.config[keyPath: other.1])
            }

            try await controller.applySetting(item.id, value: "on")

            #expect(controller.config[keyPath: field])
        }
    }
}
