// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name CLI Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliCLI
@testable import MuesliNativeApp

private let syntheticTranscript = "[10:00:01] Speaker 1: synthetic line one\n[10:00:02] Speaker 2: synthetic line two\n[10:00:03] Others: synthetic reply"

@Suite("Speaker name CLI", .serialized)
struct SpeakerNameCLITests {
    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeStore() throws -> DictationStore {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-cli-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        return store
    }

    private func makeMeeting(
        in store: DictationStore,
        title: String = "Speakers",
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

    private func jsonText(_ payload: MeetingDetailPayload) throws -> String {
        let data = try JSONEncoder().encode(payload)
        return try #require(String(data: data, encoding: .utf8))
    }

    @Test("the encoded payload shows the applied name")
    func appliedNameAppearsInPayload() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let meeting = try #require(try store.meeting(id: meetingID))
        let payload = MeetingDetailPayload(meeting, speakerNames: try store.speakerDisplayNames(meetingID: meetingID))
        let json = try jsonText(payload)

        #expect(payload.rawTranscript.contains("[10:00:01] Person A: synthetic line one"))
        #expect(json.contains("Person A: synthetic line one"))
    }

    @Test("a suggested name does not change the transcript")
    func suggestedNameIsNotApplied() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personB = try makePerson(in: store, meetingID: meetingID, identifier: "contact:b", name: "Person B")

        // A suggestion waits for review, so it never reaches the transcript.
        try store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: personB,
                score: 0.55,
                source: .voice,
                state: .suggested
            )
        )

        // The row must be stored and still waiting for review, so an unchanged
        // transcript is the suggestion held back and not a row that never landed.
        let suggestion = try #require(
            try store.speakerAssignments(meetingID: meetingID)
                .first { $0.speakerLabel == "Speaker 2" }
        )
        #expect(suggestion.state == .suggested)
        #expect(suggestion.personID == personB)
        let names = try store.speakerDisplayNames(meetingID: meetingID)
        #expect(names.isEmpty)

        let meeting = try #require(try store.meeting(id: meetingID))
        let payload = MeetingDetailPayload(meeting, speakerNames: names)

        #expect(payload.rawTranscript == meeting.rawTranscript)
        #expect(!payload.rawTranscript.contains("Person B"))
    }

    @Test("the default payload keeps the stored transcript")
    func defaultPayloadKeepsTranscript() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)

        let meeting = try #require(try store.meeting(id: meetingID))

        #expect(MeetingDetailPayload(meeting).rawTranscript == meeting.rawTranscript)
    }

    @Test("the saved transcript keeps its generic labels")
    func savedTranscriptKeepsGenericLabels() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let meeting = try #require(try store.meeting(id: meetingID))
        let payload = MeetingDetailPayload(meeting, speakerNames: try store.speakerDisplayNames(meetingID: meetingID))
        let reloaded = try #require(try store.meeting(id: meetingID))

        #expect(payload.rawTranscript.contains("[10:00:01] Person A:"))
        #expect(reloaded.rawTranscript.contains("[10:00:01] Speaker 1:"))
    }

    @Test("the payload exposes no voice vector")
    func payloadExposesNoVoiceVector() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        var vector = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        vector[0] = 0.123456
        try store.insertSpeakerVoiceprints([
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
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let meeting = try #require(try store.meeting(id: meetingID))
        let payload = MeetingDetailPayload(meeting, speakerNames: try store.speakerDisplayNames(meetingID: meetingID))
        let json = try jsonText(payload)

        #expect(payload.rawTranscript.contains("[10:00:01] Person A: synthetic line one"))
        for token in ["embedding", "voiceprint", "Voiceprint", "0.123456"] {
            #expect(!json.contains(token))
        }
        let object = try #require(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let loweredKeys = object.keys.map { $0.lowercased() }
        #expect(!loweredKeys.contains { $0.contains("voice") || $0.contains("embedding") })
    }

    @Test("a reserved label keeps its transcript line")
    func reservedLabelStaysUnchanged() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)

        let meeting = try #require(try store.meeting(id: meetingID))
        let payload = MeetingDetailPayload(meeting, speakerNames: ["Others": "Person A"])

        #expect(payload.rawTranscript.contains("[10:00:03] Others: synthetic reply"))
        #expect(!payload.rawTranscript.contains("Person A"))
    }

    @Test("transcribe --summarize hands the summary the transcript as transcribed")
    func summaryReceivesTranscribedText() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-speaker-cli-summary-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        // An echo summarizer keeps the run offline and shows the exact bytes the
        // summary received.
        let pipeline = MuesliAudioTranscriptionPipeline(
            audioPreparer: NameCheckAudioPreparer(wavURL: root.appendingPathComponent("unused.wav")),
            transcriber: NameCheckTranscriber(text: syntheticTranscript),
            summarizer: EchoSummarizer(),
            dataChangePoster: {}
        )
        let context = CLIContext(
            dbPath: root.appendingPathComponent("synthetic.db").path,
            supportDir: root.path
        )

        let result = try await pipeline.run(
            request: .init(
                sourceURL: root.appendingPathComponent("synthetic.wav"),
                model: .parakeetUnified,
                title: "Synthetic",
                summarize: true,
                saveMeeting: false
            ),
            context: context
        )

        #expect(result.summary == "ECHO\n" + syntheticTranscript)
        #expect(!FileManager.default.fileExists(atPath: context.databaseURL.path))
    }

    @Test("the summary seam resolves applied names when a meeting is known")
    func summarySeamResolvesAppliedNames() throws {
        let store = try makeStore()
        let meetingID = try makeMeeting(in: store)
        let personA = try makePerson(in: store, meetingID: meetingID, identifier: "contact:a", name: "Person A")
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personA)

        let withMeeting = MuesliAudioTranscriptionPipeline.summaryTranscript(syntheticTranscript, meetingID: meetingID, store: store)
        // A fresh transcription has no stored meeting, so an unknown meeting must
        // pass the text through byte for byte.
        let withoutMeeting = MuesliAudioTranscriptionPipeline.summaryTranscript(syntheticTranscript, meetingID: nil, store: store)

        #expect(withMeeting.contains("[10:00:01] Person A: synthetic line one"))
        #expect(withMeeting.contains("Speaker 2: synthetic line two"))
        #expect(withMeeting.contains("Others: synthetic reply"))
        #expect(withoutMeeting == syntheticTranscript)
    }
}

private struct NameCheckAudioPreparer: AudioPreparing {
    let wavURL: URL

    func prepareAudio(sourceURL: URL) async throws -> PreparedAudioFile {
        PreparedAudioFile(wavURL: wavURL, durationSeconds: 1, deleteWhenDone: false)
    }
}

private struct NameCheckTranscriber: AudioTranscribing {
    let text: String

    func transcribe(wavURL: URL, model: TranscribeModel, progress: @escaping (String) -> Void) async throws -> HeadlessTranscription {
        HeadlessTranscription(text: text, durationSeconds: nil)
    }
}

private struct EchoSummarizer: MeetingSummarizing {
    func summarize(transcript: String, title: String, supportDirectory: URL) async throws -> String {
        "ECHO\n" + transcript
    }
}
