// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Chat Export Thread Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

private final class ExportReaderThreadProbe: @unchecked Sendable {
    private let lock = NSLock()
    private var mainThreadFlags: [Bool] = []

    func record(isMainThread: Bool) {
        lock.lock()
        mainThreadFlags.append(isMainThread)
        lock.unlock()
    }

    var flags: [Bool] {
        lock.lock()
        defer { lock.unlock() }
        return mainThreadFlags
    }
}

@MainActor
@Suite("Speaker names in chat export off the main thread")
struct SpeakerChatExportThreadTests {
    private struct Fixture {
        let url: URL
        let session: MeetingChatSession
        let turn: MeetingChatTurn
    }

    private let meetingStart = Date(timeIntervalSince1970: 1_775_000_000)
    private let citedExcerpt = "Speaker 1: synthetic line one"

    private var syntheticTranscript: String {
        [
            "[00:00:01] \(citedExcerpt)",
            "[00:00:05] Speaker 2: synthetic line two",
        ].joined(separator: "\n")
    }

    // A label is confirmed against an existing meeting person, so the person is
    // attached before the assignment.
    private func makeFixture() throws -> Fixture {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("chat-export-thread-\(UUID().uuidString).db")
        let store = DictationStore(databaseURL: url)
        try store.migrateIfNeeded()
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
        try store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(
                participantIdentifier: "contact:a",
                displayName: "Person A"
            )
        )
        let personID = try #require(
            try store.searchMeetingPeople(query: "Person A").first { $0.displayName == "Person A" }?.personID
        )
        try store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: personID)
        let scope = MeetingChatScope(selection: .meetings([meetingID]))
        let chats = MeetingChatStore(databaseURL: url)
        let session = try chats.createSession(scope: scope, title: "Synthetic chat")
        var turn = try chats.beginTurn(
            sessionID: session.id,
            question: "Who spoke?",
            scope: scope,
            provider: "test",
            model: "test"
        )
        turn.citations = [
            MeetingChatCitation(
                sourceKey: "S1",
                meetingID: meetingID,
                title: "Synthetic review",
                startDate: meetingStart,
                kind: .transcript,
                excerpt: citedExcerpt,
                range: MeetingChatTextRange(location: 0, length: citedExcerpt.count),
                timestamp: "00:00:01",
                revision: "r1"
            )
        ]
        turn.originalAnswer = "Synthetic answer [[S1]]"
        turn.state = .completed
        return Fixture(url: url, session: session, turn: turn)
    }

    @Test("the exported text is the same as the text built directly")
    func exportedTextMatchesDirectBuild() async throws {
        let fixture = try makeFixture()
        let exported = await MeetingChatExporter.exportContent(
            turn: fixture.turn,
            session: fixture.session,
            useEditedDraft: false,
            databaseURL: fixture.url
        )
        let direct = MeetingChatExporter.markdown(
            turn: fixture.turn,
            session: fixture.session,
            useEditedDraft: false,
            databaseURL: fixture.url
        )
        #expect(exported == direct)
        #expect(exported.contains("Person A"))
        // The two calls share the sources code, so the block is spelled out here.
        let source = try #require(fixture.turn.citations.first)
        let sourceLine = "[1] **Synthetic review** — \(source.startDate.formatted(date: .abbreviated, time: .shortened)) · Transcript · 00:00:01"
        let sourcesBlock = [
            "## Sources",
            "",
            sourceLine,
            "",
            "    Person A: synthetic line one",
            "",
        ].joined(separator: "\n")
        #expect(exported.hasSuffix(sourcesBlock))
    }

    @Test("the export reads names off the main thread")
    func exportReadsNamesOffTheMainThread() async throws {
        let fixture = try makeFixture()
        let probe = ExportReaderThreadProbe()
        let exported = await MeetingChatExporter.exportContent(
            turn: fixture.turn,
            session: fixture.session,
            useEditedDraft: false,
            databaseURL: fixture.url,
            readExcerpts: { citations, url in
                probe.record(isMainThread: Thread.isMainThread)
                return SpeakerNameCitationText.shownExcerpts(for: citations, databaseURL: url)
            }
        )
        let flags = probe.flags
        #expect(flags.count == 1)
        #expect(flags.first == false)
        #expect(exported.contains("Person A"))
    }
}
