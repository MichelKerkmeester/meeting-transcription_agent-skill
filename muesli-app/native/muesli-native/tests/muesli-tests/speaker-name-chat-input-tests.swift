// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Chat Input Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

// Column names that belong to the local voice print tables alone.
private let voiceFieldWords: [String] = [
    "embedding",
    "voiceprint",
    "speaker_key",
    "speakerKey",
    "speech_seconds",
    "speechSeconds",
    "model_key",
    SpeakerVoiceprintModel.currentKey,
    "meeting_speaker_",
]

@Suite("Speaker name chat input", .serialized)
struct SpeakerNameChatInputTests {
    private struct Marker {
        let value: String
        let description: String
    }

    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private let rawTranscript = """
    [10:00:00] Speaker 1: synthetic line one
    [10:00:05] Speaker 2: synthetic line two
    [10:00:09] Others: synthetic reply
    """

    private func makeFixture() throws -> (
        store: DictationStore,
        chat: MeetingChatStore,
        worker: MeetingChatWorker,
        meetingID: Int64,
        personID: String,
        otherMeetingID: Int64
    ) {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("chat-speaker-names-\(UUID()).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        let meetingID = try store.insertMeeting(
            title: "Synthetic chat",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: rawTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        // The person is attached to a second meeting, so renaming shows up
        // without changing the chat meeting's own source revision.
        let otherMeetingID = try store.insertMeeting(
            title: "Synthetic other",
            calendarEventID: nil,
            startTime: meetingStart.addingTimeInterval(-600),
            endTime: meetingStart.addingTimeInterval(-540),
            rawTranscript: "[09:00:00] Speaker 1: synthetic other line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        try store.attachMeetingParticipant(
            meetingID: otherMeetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: "Person A",
                emailAddress: nil
            )
        )
        let personID = try #require(
            try store.searchMeetingPeople(query: "Person A").first(where: { $0.displayName == "Person A" })?.personID
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        return (
            store: store,
            chat: MeetingChatStore(databaseURL: url),
            worker: MeetingChatWorker(databaseURL: url),
            meetingID: meetingID,
            personID: personID,
            otherMeetingID: otherMeetingID
        )
    }

    private func newTurn(_ chat: MeetingChatStore, scope: MeetingChatScope) throws -> MeetingChatTurn {
        let session = try chat.createSession(scope: scope, title: "New chat")
        return try chat.beginTurn(sessionID: session.id, question: "Who spoke?", scope: scope, provider: "test", model: "test")
    }

    private func emptyEvidence(_ scope: MeetingChatScope) -> MeetingChatEvidence {
        .init(
            scope: scope,
            passages: [],
            dependencies: [],
            coverage: .init(eligibleMeetingCount: 1, evidenceMeetingCount: 0, isPartialRecap: false)
        )
    }

    private func promptUser(_ evidence: MeetingChatEvidence) throws -> String {
        try MeetingChatClient.makePrompt(question: "Who spoke?", evidence: evidence, history: []).user
    }

    private func syntheticVector() -> [Float] {
        (0..<SpeakerVoiceprintModel.dimension).map { Float($0 % 7 + 1) * 0.0123457 }
    }

    private func vectorBytes(of vector: [Float]) -> Data {
        vector.withUnsafeBufferPointer { Data(buffer: $0) }
    }

    // Walks a value graph so a vector, byte buffer or voice print is caught on any
    // property, array element, dictionary value, optional payload or nested struct.
    private func voiceDataPath(in value: Any, at path: String) -> String? {
        if value is [Float] { return "\(path) is [Float]" }
        if value is [Double] { return "\(path) is [Double]" }
        if value is Data { return "\(path) is Data" }
        if value is SpeakerVoiceprint { return "\(path) is SpeakerVoiceprint" }
        guard !isScalar(value) else { return nil }
        let mirror = Mirror(reflecting: value)
        for (index, child) in mirror.children.enumerated() {
            let label = child.label ?? "[\(index)]"
            if let found = voiceDataPath(in: child.value, at: "\(path).\(label)") { return found }
        }
        return nil
    }

    // Scalars carry no meeting content and their mirrors expose storage internals.
    private func isScalar(_ value: Any) -> Bool {
        value is String || value is Substring || value is Character || value is Bool
            || value is Int || value is Int8 || value is Int16 || value is Int32 || value is Int64
            || value is UInt || value is UInt8 || value is UInt16 || value is UInt32 || value is UInt64
            || value is Double || value is Float
            || value is Date || value is UUID || value is URL
    }

    // Every textual shape a leaked vector could take: encoded bytes, a truncated
    // encoding, a hex dump, the first values as text, and the local field names.
    private func markers(for vector: [Float]) -> [Marker] {
        let bytes = vectorBytes(of: vector)
        let base64 = bytes.base64EncodedString()
        let hexPrefix = bytes.prefix(32).map { String(format: "%02x", Int($0)) }.joined()
        var markers: [Marker] = [
            Marker(value: base64, description: "the stored vector encoded as base64"),
            Marker(value: String(base64.prefix(24)), description: "a truncated encoding of the stored vector"),
            Marker(value: hexPrefix, description: "the stored vector as hex bytes"),
        ]
        for index in 0..<min(3, vector.count) {
            markers.append(Marker(value: String(vector[index]), description: "a stored vector value"))
        }
        for word in voiceFieldWords {
            markers.append(Marker(value: word, description: "the field name \(word)"))
        }
        return markers
    }

    @Test("The chat prompt reads the applied name")
    func promptReadsAppliedName() async throws {
        let fixture = try makeFixture()
        let scope = MeetingChatScope(selection: .meetings([fixture.meetingID]))
        let turn = try newTurn(fixture.chat, scope: scope)
        let (result, _, _, _) = try await fixture.worker.execute(
            .readMeeting(fixture.meetingID, 0),
            turn: turn,
            evidence: emptyEvidence(scope),
            nextSourceKey: 1,
            native: true
        )

        let prompt = try MeetingChatClient.makePrompt(question: "Who spoke?", evidence: result, history: [])
        #expect(prompt.user.contains("Person A: synthetic line one"))
        #expect(prompt.user.contains("Speaker 2: synthetic line two"))
        #expect(prompt.user.contains("Others: synthetic reply"))
        #expect(!prompt.user.contains("Speaker 1: synthetic line one"))
        let keepsStoredLabel = result.passages.contains(where: { $0.excerpt.contains("Speaker 1: synthetic line one") })
        #expect(keepsStoredLabel, "stored passages keep the generic label a citation points at")
    }

    @Test("A rename reaches the next chat prompt without reindexing")
    func renameReachesNextPromptWithoutReindexing() async throws {
        let fixture = try makeFixture()
        let scope = MeetingChatScope(selection: .meetings([fixture.meetingID]))
        let firstTurn = try newTurn(fixture.chat, scope: scope)
        let first = try await fixture.worker.evidence(for: firstTurn).0
        let revision = try #require(try fixture.chat.sourceSnapshots(scope: scope).first?.revision)

        try fixture.store.attachMeetingParticipant(
            meetingID: fixture.otherMeetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: "Person C",
                emailAddress: nil
            )
        )
        try #require(try fixture.chat.sourceSnapshots(scope: scope).first?.revision == revision)

        let secondTurn = try newTurn(fixture.chat, scope: scope)
        let second = try await fixture.worker.evidence(for: secondTurn).0
        #expect(try promptUser(first).contains("Person A: synthetic line one"))
        let secondPrompt = try promptUser(second)
        #expect(secondPrompt.contains("Person C: synthetic line one"))
        #expect(!secondPrompt.contains("Person A"))
    }

    @Test("A suggested name stays out of the chat prompt")
    func suggestedNameStaysOutOfPrompt() async throws {
        let fixture = try makeFixture()
        let scope = MeetingChatScope(selection: .meetings([fixture.meetingID]))
        try fixture.store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: fixture.meetingID,
                route: .system,
                speakerLabel: "Speaker 2",
                personID: fixture.personID,
                score: 0.55,
                source: .voice,
                state: .suggested
            )
        )

        let turn = try newTurn(fixture.chat, scope: scope)
        let evidence = try await fixture.worker.evidence(for: turn).0
        let prompt = try promptUser(evidence)
        #expect(prompt.contains("Speaker 2: synthetic line two"))
        #expect(!prompt.contains("Person A: synthetic line two"))
    }

    @Test("No voice data reaches the chat input")
    func noVoiceDataReachesChatInput() async throws {
        let fixture = try makeFixture()
        let scope = MeetingChatScope(selection: .meetings([fixture.meetingID]))
        let vector = syntheticVector()
        try fixture.store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: fixture.meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: vector,
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
        let stored = try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID)
        try #require(stored.contains(where: { $0.speakerLabel == "Speaker 1" }))

        let turn = try newTurn(fixture.chat, scope: scope)
        let (result, _, _, _) = try await fixture.worker.execute(
            .readMeeting(fixture.meetingID, 0),
            turn: turn,
            evidence: emptyEvidence(scope),
            nextSourceKey: 1,
            native: true
        )
        let prompt = try MeetingChatClient.makePrompt(question: "Who spoke?", evidence: result, history: [])
        let text = prompt.system + prompt.user
        // A scan over an empty packet proves nothing, so the packet must hold the
        // cited line and the prompt must show that line under its applied name.
        let citedLine = try #require(
            result.passages.first { $0.kind == .transcript && $0.excerpt.contains("Speaker 1: synthetic line one") }
        )
        #expect(citedLine.excerpt.contains("synthetic line one"))
        #expect(text.contains("Person A: synthetic line one"), "the chat input carries the cited line")
        for marker in markers(for: vector) {
            #expect(!text.contains(marker.value), "chat input leaks \(marker.description)")
        }
        let leakPath = voiceDataPath(in: result, at: "evidence")
        #expect(leakPath == nil, "chat evidence carries voice data at \(leakPath ?? "none")")
    }
}
