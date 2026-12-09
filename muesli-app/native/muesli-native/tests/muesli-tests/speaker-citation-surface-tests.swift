// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Citation Surface Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliCore
@testable import MuesliNativeApp

private struct CitationVoiceMarker {
    let value: String
    let label: String
}

// Every textual shape a stored vector could take: encoded bytes, a truncated
// encoding, a hex dump, the first values as text, and the print's own keys.
private func citationVoiceMarkers(of stored: SpeakerVoiceprint) -> [CitationVoiceMarker] {
    let bytes = stored.embedding.withUnsafeBufferPointer { Data(buffer: $0) }
    let base64 = bytes.base64EncodedString()
    let hexPrefix = bytes.prefix(32).map { String(format: "%02x", Int($0)) }.joined()
    var markers: [CitationVoiceMarker] = [
        CitationVoiceMarker(value: stored.speakerKey, label: "the speaker key"),
        CitationVoiceMarker(value: stored.modelKey, label: "the model key"),
        CitationVoiceMarker(value: base64, label: "the stored vector encoded as base64"),
        CitationVoiceMarker(value: String(base64.prefix(24)), label: "a truncated encoding of the stored vector"),
        CitationVoiceMarker(value: hexPrefix, label: "the stored vector as hex bytes"),
    ]
    for index in 0..<min(3, stored.embedding.count) {
        markers.append(CitationVoiceMarker(value: String(stored.embedding[index]), label: "a stored vector value"))
    }
    return markers
}

@MainActor
@Suite("Speaker names on citation surfaces")
struct SpeakerCitationSurfaceTests {
    private struct Fixture {
        let url: URL
        let store: DictationStore
        let worker: MeetingChatWorker
        let meetingID: Int64
        let teachingMeetingID: Int64
        let session: MeetingChatSession
        let turn: MeetingChatTurn
        let evidence: MeetingChatEvidence
    }

    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)

    private var syntheticTranscript: String {
        [
            "[00:00:01] Speaker 1: synthetic line one",
            "[00:00:05] Speaker 2: synthetic line two",
            "[00:00:09] Others: synthetic reply",
        ].joined(separator: "\n")
    }

    private var renumberedTranscript: String {
        [
            "[00:00:01] Speaker 2: synthetic line one",
            "[00:00:05] Speaker 1: synthetic line two",
            "[00:00:09] Others: synthetic reply",
        ].joined(separator: "\n")
    }

    private func makeFixture() throws -> Fixture {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("citation-surfaces-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
        let teachingMeetingID = try store.insertMeeting(
            title: "Synthetic teaching",
            calendarEventID: nil,
            startTime: meetingStart.addingTimeInterval(-600),
            endTime: meetingStart.addingTimeInterval(-540),
            rawTranscript: "[00:00:01] Speaker 1: synthetic other line",
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        let personID = try teach(person: "person-a", on: teachingMeetingID, in: store)
        let meetingID = try store.insertMeeting(
            title: "Synthetic review",
            calendarEventID: nil,
            startTime: meetingStart,
            endTime: meetingStart.addingTimeInterval(120),
            rawTranscript: syntheticTranscript,
            formattedNotes: "",
            micAudioPath: nil,
            systemAudioPath: nil
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        let scope = MeetingChatScope(selection: .meetings([meetingID]))
        let chats = MeetingChatStore(databaseURL: url)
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
            worker: MeetingChatWorker(databaseURL: url),
            meetingID: meetingID,
            teachingMeetingID: teachingMeetingID,
            session: session,
            turn: turn,
            evidence: evidence
        )
    }

    private func basisVector(at index: Int) -> [Float] {
        var values = [Float](repeating: 0, count: SpeakerVoiceprintModel.dimension)
        values[index] = 1
        return values
    }

    // A person learns a voice on the teaching meeting, so a rename never edits
    // the meeting the citation came from.
    private func teach(person: String, on meetingID: Int64, in store: DictationStore) throws -> String {
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: person,
                emailAddress: nil
            )
        )
        let personID = try #require(
            try store.searchMeetingPeople(query: person).first { $0.displayName == person }?.personID
        )
        try store.insertSpeakerVoiceprints([
            SpeakerVoiceprint(
                meetingID: meetingID,
                route: .system,
                speakerLabel: "Speaker 1",
                speakerKey: "system:1",
                embedding: basisVector(at: 0),
                modelKey: SpeakerVoiceprintModel.currentKey,
                speechSeconds: 12
            )
        ])
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        return personID
    }

    private func renamePerson(to name: String, in fixture: Fixture) throws {
        try fixture.store.attachMeetingParticipant(
            meetingID: fixture.teachingMeetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: name,
                emailAddress: nil
            )
        )
    }

    private func makeCitation(in fixture: Fixture) async throws -> MeetingChatCitation {
        let (evidence, _, _, _) = try await fixture.worker.execute(
            .readMeeting(fixture.meetingID, 0),
            turn: fixture.turn,
            evidence: fixture.evidence,
            nextSourceKey: 1,
            native: true
        )
        let passage = try #require(
            evidence.passages.first {
                $0.kind == .transcript && $0.excerpt.contains("Speaker 1: synthetic line one")
            }
        )
        return passage.citation
    }

    // A rename must never rewrite the excerpt saved with the citation, so the
    // citation is saved once and read back from the chat store after the rename.
    private func saveCitation(_ citation: MeetingChatCitation, in fixture: Fixture) throws {
        let saved = try MeetingChatStore(databaseURL: fixture.url).finishTurn(
            turnID: fixture.turn.id,
            answer: "Synthetic answer [[\(citation.sourceKey)]]",
            citations: [citation],
            dependencies: []
        )
        try #require(saved)
    }

    private func storedCitation(_ sourceKey: String, in fixture: Fixture) throws -> MeetingChatCitation {
        let stored = try #require(
            try MeetingChatStore(databaseURL: fixture.url)
                .turns(sessionID: fixture.session.id)
                .first { $0.id == fixture.turn.id }
        )
        return try #require(stored.citations.first { $0.sourceKey == sourceKey })
    }

    private func turnCiting(_ citation: MeetingChatCitation, in fixture: Fixture) -> MeetingChatTurn {
        var turn = fixture.turn
        turn.citations = [citation]
        turn.originalAnswer = "Synthetic answer [[\(citation.sourceKey)]]"
        return turn
    }

    private func currentTranscript(in fixture: Fixture) throws -> String {
        try #require(try fixture.store.meeting(id: fixture.meetingID)?.rawTranscript)
    }

    private func appliedNames(in fixture: Fixture) throws -> [String: String] {
        try fixture.store.speakerDisplayNames(meetingID: fixture.meetingID)
    }

    private func sourcesPreview(for citation: MeetingChatCitation, in fixture: Fixture) -> String {
        let shown = SpeakerNameCitationText.shownExcerpts(for: [citation], databaseURL: fixture.url)
        let passage = MeetingChatSourceGroup.grouped([citation])[0].passages[0]
        return passage.preview(showing: shown[citation.sourceKey])
    }

    private func export(for citation: MeetingChatCitation, in fixture: Fixture) -> String {
        MeetingChatExporter.markdown(
            turn: turnCiting(citation, in: fixture),
            session: fixture.session,
            useEditedDraft: false,
            databaseURL: fixture.url
        )
    }

    @Test("The sources list shows the person's name and follows a rename")
    func sourcesListShowsNameAndFollowsRename() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(in: fixture)
        let storedExcerpt = citation.excerpt
        try saveCitation(citation, in: fixture)

        let preview = sourcesPreview(for: citation, in: fixture)
        #expect(preview.contains("person-a: synthetic line one"))
        #expect(!preview.contains("Speaker 1:"))

        try renamePerson(to: "person-b", in: fixture)

        let renamed = sourcesPreview(for: citation, in: fixture)
        #expect(renamed.contains("person-b: synthetic line one"))
        #expect(!renamed.contains("person-a"))
        #expect(storedExcerpt.contains("Speaker 1: synthetic line one"))
        // The excerpt kept beside the citation is what opening it searches for, so
        // it is read back from the chat store after the rename.
        let reloaded = try storedCitation(citation.sourceKey, in: fixture)
        #expect(reloaded.excerpt == storedExcerpt)
        #expect(reloaded.excerpt.contains("Speaker 1: synthetic line one"))
    }

    @Test("The sources list shows the stored label when the passage left the transcript")
    func sourcesListKeepsStoredLabelWhenPassageLeftTranscript() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(in: fixture)
        // A re-transcription renumbered the voices, so the cited words now sit under another label.
        try fixture.store.updateMeetingTranscript(id: fixture.meetingID, rawTranscript: renumberedTranscript)

        let preview = sourcesPreview(for: citation, in: fixture)
        #expect(preview.contains("Speaker 1: synthetic line one"))
        #expect(!preview.contains("person-a"))
    }

    @Test("The referenced passage banner shows the person's name and follows a rename")
    func bannerShowsNameAndFollowsRename() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(in: fixture)
        let transcript = try currentTranscript(in: fixture)
        let storedExcerpt = citation.excerpt
        try saveCitation(citation, in: fixture)

        let banner = SpeakerNameCitationText.excerpt(
            for: citation,
            currentTranscript: transcript,
            names: try appliedNames(in: fixture)
        )
        #expect(banner.contains("person-a: synthetic line one"))
        #expect(!banner.contains("Speaker 1:"))

        try renamePerson(to: "person-b", in: fixture)

        let renamed = SpeakerNameCitationText.excerpt(
            for: citation,
            currentTranscript: transcript,
            names: try appliedNames(in: fixture)
        )
        #expect(renamed.contains("person-b: synthetic line one"))
        #expect(!renamed.contains("person-a"))
        // The excerpt kept beside the citation is what opening it searches for, so
        // it is read back from the chat store after the rename.
        let reloaded = try storedCitation(citation.sourceKey, in: fixture)
        #expect(reloaded.excerpt == storedExcerpt)
        #expect(reloaded.excerpt.contains("Speaker 1: synthetic line one"))
    }

    @Test("The banner shows the stored label when the passage left the transcript")
    func bannerKeepsStoredLabelWhenPassageLeftTranscript() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(in: fixture)
        try fixture.store.updateMeetingTranscript(id: fixture.meetingID, rawTranscript: renumberedTranscript)

        let banner = SpeakerNameCitationText.excerpt(
            for: citation,
            currentTranscript: try currentTranscript(in: fixture),
            names: try appliedNames(in: fixture)
        )
        #expect(banner == citation.excerpt)
        #expect(banner.contains("Speaker 1: synthetic line one"))
        #expect(!banner.contains("person-a"))
    }

    @Test("The markdown export shows the person's name and follows a rename")
    func exportShowsNameAndFollowsRename() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(in: fixture)
        let storedExcerpt = citation.excerpt
        try saveCitation(citation, in: fixture)

        let markdown = export(for: citation, in: fixture)
        #expect(markdown.contains("person-a: synthetic line one"))
        #expect(!markdown.contains("Speaker 1:"))

        try renamePerson(to: "person-b", in: fixture)

        let renamed = export(for: citation, in: fixture)
        #expect(renamed.contains("person-b: synthetic line one"))
        #expect(!renamed.contains("person-a"))
        // The excerpt kept beside the citation is what opening it searches for, so
        // it is read back from the chat store after the rename.
        let reloaded = try storedCitation(citation.sourceKey, in: fixture)
        #expect(reloaded.excerpt == storedExcerpt)
        #expect(reloaded.excerpt.contains("Speaker 1: synthetic line one"))
    }

    @Test("The export shows the stored label when the passage left the transcript")
    func exportKeepsStoredLabelWhenPassageLeftTranscript() async throws {
        let fixture = try makeFixture()
        let citation = try await makeCitation(in: fixture)
        try fixture.store.updateMeetingTranscript(id: fixture.meetingID, rawTranscript: renumberedTranscript)

        let markdown = export(for: citation, in: fixture)
        #expect(markdown.contains("Speaker 1: synthetic line one"))
        #expect(!markdown.contains("person-a"))
    }

    @Test("No voice data reaches the citation surfaces")
    func noVoiceDataReachesCitationSurfaces() async throws {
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
        let stored = try #require(
            try fixture.store.speakerVoiceprints(meetingID: fixture.meetingID)
                .first { $0.speakerLabel == "Speaker 1" }
        )
        let citation = try await makeCitation(in: fixture)

        let surfaces = [
            sourcesPreview(for: citation, in: fixture),
            SpeakerNameCitationText.excerpt(
                for: citation,
                currentTranscript: try currentTranscript(in: fixture),
                names: try appliedNames(in: fixture)
            ),
            export(for: citation, in: fixture),
        ]
        // A blank surface would pass the scan below without showing anything cited,
        // so every surface must carry the cited line under its applied name.
        for surface in surfaces {
            #expect(surface.contains("person-a: synthetic line one"), "a citation surface lost the cited line")
            for marker in citationVoiceMarkers(of: stored) {
                #expect(!surface.contains(marker.value), "a citation surface shows \(marker.label)")
            }
        }
    }
}
