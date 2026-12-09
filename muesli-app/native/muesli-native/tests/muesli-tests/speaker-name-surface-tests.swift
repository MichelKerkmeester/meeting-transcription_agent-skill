// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Surface Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliCLI
@testable import MuesliNativeApp

private let syntheticTranscript = "[10:00:01] Speaker 1: synthetic line one\n[10:00:02] Speaker 2: synthetic line two\n[10:00:03] Others: synthetic reply"

@Suite("Speaker name surfaces", .serialized)
struct SpeakerNameSurfaceTests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private struct Surfaces {
        let viewLabel: String
        let exportMarkdown: [String]
        let cliJSON: String
        let cliTranscript: String
        let summaryInput: String
    }

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-surface-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(
        in store: DictationStore,
        title: String = "Speaker surfaces",
        rawTranscript: String = syntheticTranscript
    ) throws -> Int64 {
        try store.insertMeeting(
            title: title,
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: rawTranscript,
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
        email: String? = nil,
        searchFor: String? = nil
    ) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: identifier,
                displayName: name,
                emailAddress: email
            )
        )
        let matches = try store.searchMeetingPeople(query: searchFor ?? name)
        return try #require(matches.first { $0.displayName == name }?.personID)
    }

    private func jsonText(_ payload: MeetingDetailPayload) throws -> String {
        let data = try JSONEncoder().encode(payload)
        return try #require(String(data: data, encoding: .utf8))
    }

    /// Reads the meeting look, the exports, the CLI read and the summary input in
    /// one go. Every surface reads its own names from the store on each call, so
    /// asking twice is the only way to see a rename or an undo land.
    private func readSurfaces(store: DictationStore, meetingID: Int64) throws -> Surfaces {
        let names = try store.speakerDisplayNames(meetingID: meetingID)
        let meeting = try #require(try store.meeting(id: meetingID))
        let payload = MeetingDetailPayload(meeting, speakerNames: names)
        return Surfaces(
            viewLabel: SpeakerNameLayer.displayName(for: "Speaker 1", names: names),
            exportMarkdown: [MeetingExportContent.transcript, .fullMeeting].map { content in
                MeetingExporter.buildMarkdown(meeting: meeting, content: content, speakerNames: names)
            },
            cliJSON: try jsonText(payload),
            cliTranscript: payload.rawTranscript,
            summaryInput: SpeakerNameSummaryInput.transcript(
                meeting.rawTranscript,
                meetingID: meetingID,
                store: store
            )
        )
    }

    /// Flattens the surfaces that carry transcript text so a leak check covers
    /// all of them. The label names the surface a failure came from, because a
    /// bare failing string does not say which reader leaked.
    private func textSurfaces(_ surfaces: Surfaces) -> [(surface: String, text: String)] {
        var texts: [(surface: String, text: String)] = surfaces.exportMarkdown.enumerated().map { index, markdown in
            (surface: "export text \(index + 1)", text: markdown)
        }
        texts.append((surface: "CLI JSON", text: surfaces.cliJSON))
        texts.append((surface: "CLI transcript", text: surfaces.cliTranscript))
        texts.append((surface: "summary input", text: surfaces.summaryInput))
        return texts
    }

    @Test("An applied name shows on every surface")
    func appliedNameShowsOnEverySurface() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let surfaces = try readSurfaces(store: store, meetingID: meetingID)

        #expect(surfaces.viewLabel == "Person A")
        for surface in textSurfaces(surfaces) {
            #expect(surface.text.contains("Person A: synthetic line one"), "\(surface.surface) lost the applied name")
            #expect(!surface.text.contains("Speaker 1: synthetic line one"), "\(surface.surface) kept the label")
            // A name belongs to one label, so the other speakers keep their wording.
            #expect(surface.text.contains("Speaker 2: synthetic line two"), "\(surface.surface) changed another speaker")
            #expect(surface.text.contains("Others: synthetic reply"), "\(surface.surface) changed a reserved label")
        }
    }

    @Test("A rename reaches every surface on the next read")
    func renamedNameReachesEverySurface() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        let beforeRename = try readSurfaces(store: store, meetingID: meetingID)
        #expect(beforeRename.viewLabel == "Person A")

        // Attaching the same contact identifier again is the rename path: the
        // person keeps its identity and takes the newer name.
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: "Person C",
                emailAddress: nil
            )
        )
        let renamedNames = try store.speakerDisplayNames(meetingID: meetingID)
        try #require(renamedNames["Speaker 1"] == "Person C")

        let surfaces = try readSurfaces(store: store, meetingID: meetingID)

        #expect(surfaces.viewLabel == "Person C")
        for surface in textSurfaces(surfaces) {
            #expect(surface.text.contains("Person C: synthetic line one"), "\(surface.surface) kept the old name")
            #expect(!surface.text.contains("Person A"), "\(surface.surface) still shows the old name")
            #expect(surface.text.contains("Speaker 2: synthetic line two"), "\(surface.surface) changed another speaker")
            #expect(surface.text.contains("Others: synthetic reply"), "\(surface.surface) changed a reserved label")
        }
    }

    @Test("Undoing the assignment returns every surface to the label")
    func undoRestoresEverySurface() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        let applied = try readSurfaces(store: store, meetingID: meetingID)
        #expect(applied.viewLabel == "Person A")

        try store.deleteSpeakerAssignment(meetingID: meetingID, route: .system, label: "Speaker 1")
        let surfaces = try readSurfaces(store: store, meetingID: meetingID)
        let meeting = try #require(try store.meeting(id: meetingID))

        #expect(surfaces.viewLabel == "Speaker 1")
        for surface in textSurfaces(surfaces) {
            #expect(surface.text.contains("Speaker 1: synthetic line one"), "\(surface.surface) lost the label")
            #expect(!surface.text.contains("Person A"), "\(surface.surface) kept a removed name")
        }
        // With no names left the transcript readers pass the recording through
        // untouched, so an undo cannot leave a rewritten copy behind.
        #expect(surfaces.cliTranscript == meeting.rawTranscript)
        #expect(surfaces.summaryInput == meeting.rawTranscript)
        #expect(Array(surfaces.cliTranscript.utf8) == Array(meeting.rawTranscript.utf8))
        #expect(Array(surfaces.summaryInput.utf8) == Array(meeting.rawTranscript.utf8))
    }

    @Test("The saved transcript never changes")
    func savedTranscriptNeverChanges() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")

        func expectSavedTranscript() throws {
            let saved = try #require(try store.meeting(id: meetingID))
            #expect(saved.rawTranscript == syntheticTranscript)
            #expect(Array(saved.rawTranscript.utf8) == Array(syntheticTranscript.utf8))
        }

        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        try expectSavedTranscript()

        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: "Person C",
                emailAddress: nil
            )
        )
        try expectSavedTranscript()

        try store.deleteSpeakerAssignment(meetingID: meetingID, route: .system, label: "Speaker 1")
        try expectSavedTranscript()
    }

    @Test("No voice data reaches any surface")
    func voiceDataReachesNoSurface() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        // A contact saved without a name carries its address instead, so an
        // address-shaped name is what a surface would show if the rule broke.
        let address = "speakercontact" + String(UnicodeScalar(UInt8(64))) + "example.test"
        let addressPerson = try makePerson(
            in: store,
            meetingID: meetingID,
            identifier: "contact:b",
            name: address,
            email: address,
            searchFor: "speakercontact"
        )

        var vector = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        vector[0] = 0.123456
        vector[1] = 0.654321
        #expect(vector.count == 256)
        let vectorBytes = vector.withUnsafeBufferPointer { Data(buffer: $0) }
        let vectorBase64 = vectorBytes.base64EncodedString()
        let vectorBase64Prefix = String(vectorBase64.prefix(16))
        let vectorBytePrefix = Data(vectorBytes.prefix(16))

        let inserted = try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                personID: personA,
                confirmed: true,
                embedding: vector,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
        // The print has to be really stored, otherwise the absence checks below
        // would pass against an empty table.
        #expect(inserted == 1)
        #expect(try store.speakerVoiceprints(meetingID: meetingID).count == 1)

        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 2", personID: addressPerson)
        // The absence check below only proves something once the address is the
        // name the store really holds for that label.
        let storedNames = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(storedNames["Speaker 2"] == address)
        let surfaces = try readSurfaces(store: store, meetingID: meetingID)

        let voiceTokens = [
            "0.123456",
            "0.654321",
            "embedding",
            "Embedding",
            "voiceprint",
            "Voiceprint",
            vectorBase64,
            vectorBase64Prefix,
        ]
        for surface in textSurfaces(surfaces) {
            // The absence checks below only mean something over text that
            // carries the named transcript line in the first place.
            #expect(
                surface.text.contains("Person A: synthetic line one"),
                "\(surface.surface) carries no named transcript line"
            )
            #expect(!surface.text.contains(address), "\(surface.surface) exposes an address")
            for token in voiceTokens {
                #expect(!surface.text.contains(token), "\(surface.surface) exposes voice data")
            }
            let bytes = Data(surface.text.utf8)
            #expect(bytes.range(of: vectorBytePrefix) == nil, "\(surface.surface) exposes the raw vector")
        }

        let object = try #require(
            try JSONSerialization.jsonObject(with: Data(surfaces.cliJSON.utf8)) as? [String: Any]
        )
        let loweredKeys = object.keys.map { $0.lowercased() }
        #expect(!loweredKeys.contains { $0.contains("voice") })
        #expect(!loweredKeys.contains { $0.contains("embedding") })
    }

    @Test("Clearing a name in the meeting view reaches the row the name sits on")
    @MainActor
    func clearUsesTheAssignmentRoute() async throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        var vector = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        vector[0] = 1
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .mixed,
                speakerLabel: "Speaker 1",
                speakerKey: "mixed:a",
                embedding: vector,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 20
            )
        ])
        try store.upsertSpeakerAssignment(SpeakerAssignment(
            meetingID: meetingID,
            route: .system,
            speakerLabel: "Speaker 1",
            personID: personA,
            source: .user,
            state: .applied,
            locked: true
        ))
        let model = MeetingSpeakerNamesModel(meetingID: meetingID, databaseURL: store.resolvedDatabaseURL)
        await model.reload()
        #expect(model.displayName(for: "Speaker 1") == "Person A")

        await model.clear(label: "Speaker 1")

        #expect(try store.speakerDisplayNames(meetingID: meetingID).isEmpty)
        #expect(model.displayName(for: "Speaker 1") == "Speaker 1")
    }
}
