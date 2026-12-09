// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Name Citation Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

// Column names that belong to the local voice print tables alone.
private let citationVoiceFieldWords: [String] = [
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

private struct CitationVoiceMarker {
    let value: String
    let label: String
}

// Every textual shape a leaked vector could take: encoded bytes, a truncated
// encoding, a hex dump, the first values as text, and the local field names.
private func citationVoiceMarkers(for vector: [Float]) -> [CitationVoiceMarker] {
    let bytes = vector.withUnsafeBufferPointer { Data(buffer: $0) }
    let base64 = bytes.base64EncodedString()
    let hexPrefix = bytes.prefix(32).map { String(format: "%02x", Int($0)) }.joined()
    var markers: [CitationVoiceMarker] = [
        CitationVoiceMarker(value: base64, label: "the stored vector encoded as base64"),
        CitationVoiceMarker(value: String(base64.prefix(24)), label: "a truncated encoding of the stored vector"),
        CitationVoiceMarker(value: hexPrefix, label: "the stored vector as hex bytes"),
    ]
    for index in 0..<min(3, vector.count) {
        markers.append(CitationVoiceMarker(value: String(vector[index]), label: "a stored vector value"))
    }
    for word in citationVoiceFieldWords {
        markers.append(CitationVoiceMarker(value: word, label: "the field name \(word)"))
    }
    return markers
}

@Suite("Speaker names in citations", .serialized)
struct SpeakerNameCitationTests {
    private struct Fixture {
        let url: URL
        let store: DictationStore
        let chats: MeetingChatStore
        let worker: MeetingChatWorker
        let meetingID: Int64
        let otherMeetingID: Int64
        let scope: MeetingChatScope
        let turn: MeetingChatTurn
        let evidence: MeetingChatEvidence
    }

    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private func makeFixture() throws -> Fixture {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("citation-speaker-names-\(UUID()).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        let transcript = """
        [10:00:00] Speaker 1: synthetic line one
        [10:00:05] Speaker 2: synthetic line two
        [10:00:09] Others: synthetic reply
        """
        let meetingID = try store.insertMeeting(
            title: "Synthetic chat",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: transcript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        // The person is attached to a second meeting, so a rename changes the
        // name without changing the cited meeting's own source revision.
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
            try store.searchMeetingPeople(query: "Person A")
                .first(where: { $0.displayName == "Person A" })?.personID
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        let chats = MeetingChatStore(databaseURL: url)
        let scope = MeetingChatScope(selection: .meetings([meetingID]))
        let session = try chats.createSession(scope: scope, title: "New chat")
        let turn = try chats.beginTurn(
            sessionID: session.id,
            question: "Who spoke?",
            scope: scope,
            provider: "test",
            model: "test"
        )
        let evidence = MeetingChatEvidence(
            scope: scope,
            passages: [],
            dependencies: [],
            coverage: .init(eligibleMeetingCount: 1, evidenceMeetingCount: 0, isPartialRecap: false)
        )
        return Fixture(
            url: url,
            store: store,
            chats: chats,
            worker: MeetingChatWorker(databaseURL: url),
            meetingID: meetingID,
            otherMeetingID: otherMeetingID,
            scope: scope,
            turn: turn,
            evidence: evidence
        )
    }

    private func rename(in store: DictationStore, otherMeetingID: Int64, to name: String) throws {
        try store.attachMeetingParticipant(
            meetingID: otherMeetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: name,
                emailAddress: nil
            )
        )
    }

    // Takes only Sendable values so the fixture's store stays in the test task.
    private func makeCitation(
        worker: MeetingChatWorker,
        meetingID: Int64,
        turn: MeetingChatTurn,
        evidence: MeetingChatEvidence
    ) async throws -> MeetingChatCitation {
        let (result, _, _, _) = try await worker.execute(
            .readMeeting(meetingID, 0),
            turn: turn,
            evidence: evidence,
            nextSourceKey: 1,
            native: true
        )
        let passage = try #require(
            result.passages.first(where: {
                $0.kind == .transcript && $0.excerpt.contains("Speaker 1: synthetic line one")
            })
        )
        return passage.citation
    }

    @Test("A rename changes the citation's displayed text")
    func renameChangesDisplayedText() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(
            worker: fixture.worker,
            meetingID: fixture.meetingID,
            turn: fixture.turn,
            evidence: fixture.evidence
        )

        let shown = await SpeakerNameCitationText.displayedExcerpt(for: citation, databaseURL: fixture.url)
        #expect(shown.contains("Person A: synthetic line one"))
        #expect(!shown.contains("Speaker 1: synthetic line one"))
        #expect(citation.excerpt.contains("Speaker 1: synthetic line one"))

        try rename(in: fixture.store, otherMeetingID: fixture.otherMeetingID, to: "Person C")
        let renamed = await SpeakerNameCitationText.displayedExcerpt(for: citation, databaseURL: fixture.url)
        #expect(renamed.contains("Person C: synthetic line one"))
        #expect(!renamed.contains("Person A"))
    }

    @Test("Citation lookup still finds its passage after a rename")
    func lookupFindsPassageAfterRename() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(
            worker: fixture.worker,
            meetingID: fixture.meetingID,
            turn: fixture.turn,
            evidence: fixture.evidence
        )
        try rename(in: fixture.store, otherMeetingID: fixture.otherMeetingID, to: "Person C")

        let meeting = try fixture.store.meeting(id: fixture.meetingID)
        let record = try #require(meeting)
        let transcript = record.rawTranscript
        let target = MeetingChatDocumentTarget(citation: citation, sessionID: UUID())
        let range = try #require(target.locate(in: transcript))
        #expect((transcript as NSString).substring(with: range) == citation.excerpt)

        let shown = await SpeakerNameCitationText.displayedExcerpt(for: citation, databaseURL: fixture.url)
        #expect(shown != citation.excerpt)
        #expect((transcript as NSString).range(of: shown).location == NSNotFound)
    }

    @Test("A citation whose passage left the transcript shows its stored text")
    func citationOutsideCurrentTranscriptShowsStoredText() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(
            worker: fixture.worker,
            meetingID: fixture.meetingID,
            turn: fixture.turn,
            evidence: fixture.evidence
        )
        // A re-transcription renumbered the voices, so the cited words now sit under another label.
        try fixture.store.updateMeetingTranscript(id: fixture.meetingID, rawTranscript: """
        [10:00:00] Speaker 2: synthetic line one
        [10:00:05] Speaker 1: synthetic line two
        [10:00:09] Others: synthetic reply
        """)

        let shown = await SpeakerNameCitationText.displayedExcerpt(for: citation, databaseURL: fixture.url)

        #expect(shown == citation.excerpt)
        #expect(!shown.contains("Person A"))
    }

    @Test("No voice data reaches a citation")
    func noVoiceDataReachesCitation() async throws {
        let fixture = try makeFixture()
        let vector = (0..<SpeakerVoiceprintModel.dimension).map { Float($0 % 7 + 1) * 0.0123457 }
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

        let citation = try await makeCitation(
            worker: fixture.worker,
            meetingID: fixture.meetingID,
            turn: fixture.turn,
            evidence: fixture.evidence
        )
        let shown = await SpeakerNameCitationText.displayedExcerpt(for: citation, databaseURL: fixture.url)

        // An empty excerpt would pass the scan below without showing anything cited,
        // so the stored and the shown text must both carry the synthetic line.
        #expect(citation.excerpt.contains("Speaker 1: synthetic line one"))
        #expect(shown.contains("Person A: synthetic line one"), "the citation shows the cited line")
        for marker in citationVoiceMarkers(for: vector) {
            #expect(!shown.contains(marker.value), "citation text leaks \(marker.label)")
            #expect(!citation.excerpt.contains(marker.value), "citation excerpt leaks \(marker.label)")
        }
        for child in Mirror(reflecting: citation).children {
            #expect(!(child.value is [Float]), "citation carries a stored vector")
            #expect(!(child.value is SpeakerVoiceprint), "citation carries a voice print")
        }
    }
}
