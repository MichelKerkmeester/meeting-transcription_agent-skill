// ───────────────────────────────────────────────────────────────
// MODULE: Transcript Find Tests
// ───────────────────────────────────────────────────────────────
import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("Transcript find")
struct TranscriptFindTests {
    private func messages(_ transcript: String) -> [TranscriptChatMessage] {
        TranscriptChatMessage.messages(from: transcript)
    }

    @Test("matching ids follow message order and ignore case")
    func matchIDsIgnoreCase() {
        let found = messages("""
        [10:00:00] Speaker 1: The launch timeline changed.
        [10:00:04] Speaker 1: Nothing here.
        [10:00:09] Speaker 2: The LAUNCH date moved.
        """)

        #expect(TranscriptFind.matchIDs(in: found, query: "launch", speaker: nil) == [0, 2])
        #expect(TranscriptFind.matchIDs(in: found, query: "  Launch  ", speaker: nil) == [0, 2])
        #expect(TranscriptFind.matchIDs(in: found, query: "timeline", speaker: nil) == [0])
    }

    @Test("matching ignores diacritics")
    func matchIDsIgnoreDiacritics() {
        let found = messages("""
        [10:00:00] Speaker 1: Dobrý den.
        [10:00:03] Speaker 2: Na shledanou.
        """)

        #expect(TranscriptFind.matchIDs(in: found, query: "dobry", speaker: nil) == [0])
        #expect(TranscriptFind.matchIDs(in: found, query: "DOBRÝ", speaker: nil) == [0])
    }

    @Test("a speaker filter keeps only that speaker's matches")
    func matchIDsWithSpeaker() {
        let found = messages("""
        [10:00:00] Speaker 1: The launch timeline changed.
        [10:00:04] Speaker 2: The launch date moved.
        [10:00:09] Speaker 1: The launch review is booked.
        """)

        #expect(TranscriptFind.matchIDs(in: found, query: "launch", speaker: "Speaker 1") == [0, 2])
        #expect(TranscriptFind.matchIDs(in: found, query: "launch", speaker: "Speaker 2") == [1])
        #expect(TranscriptFind.matchIDs(in: found, query: "launch", speaker: "Speaker 3").isEmpty)
    }

    @Test("a blank query matches nothing")
    func blankQueryMatchesNothing() {
        let found = messages("""
        [10:00:00] Speaker 1: The launch timeline changed.
        """)

        #expect(TranscriptFind.matchIDs(in: found, query: "", speaker: nil).isEmpty)
        #expect(TranscriptFind.matchIDs(in: found, query: "   ", speaker: nil).isEmpty)
    }

    @Test("visible messages narrow to one speaker")
    func visibleMessages() {
        let found = messages("""
        [10:00:00] Speaker 1: One.
        [10:00:02] Speaker 2: Two.
        [10:00:04] Speaker 1: Three.
        """)

        #expect(TranscriptFind.visibleMessages(found, speaker: nil).map(\.id) == [0, 1, 2])
        #expect(TranscriptFind.visibleMessages(found, speaker: "Speaker 1").map(\.id) == [0, 2])
        #expect(TranscriptFind.visibleMessages(found, speaker: "Speaker 2").map(\.id) == [1])
    }

    @Test("speakers are distinct and keep their first appearance order")
    func speakersInFirstAppearanceOrder() {
        let found = messages("""
        [10:00:00] Speaker 2: One.
        A line with no speaker at all.
        [10:00:04] Speaker 1: Two.
        [10:00:06] Speaker 2: Three.
        """)

        #expect(TranscriptFind.speakers(in: found) == ["Speaker 2", "Speaker 1"])
    }

    @Test("stepping wraps at both ends and starts from either edge")
    func stepping() {
        #expect(TranscriptFind.step(from: nil, count: 0, forward: true) == nil)
        #expect(TranscriptFind.step(from: nil, count: 0, forward: false) == nil)
        #expect(TranscriptFind.step(from: nil, count: 3, forward: true) == 0)
        #expect(TranscriptFind.step(from: nil, count: 3, forward: false) == 2)
        #expect(TranscriptFind.step(from: 0, count: 3, forward: true) == 1)
        #expect(TranscriptFind.step(from: 2, count: 3, forward: true) == 0)
        #expect(TranscriptFind.step(from: 0, count: 3, forward: false) == 2)
        #expect(TranscriptFind.step(from: 2, count: 3, forward: false) == 1)
    }

    @Test("the counter names the position in the match list")
    func counterLabel() {
        #expect(TranscriptFind.counterLabel(index: nil, count: 0) == "No matches")
        #expect(TranscriptFind.counterLabel(index: nil, count: 12) == "1 of 12")
        #expect(TranscriptFind.counterLabel(index: 2, count: 12) == "3 of 12")
    }

    @Test("command F finds inside an open meeting unless shift asks for global search")
    func commandFTarget() {
        #expect(TranscriptFind.commandFTarget(meetingOpen: true, shift: false) == .transcriptFind)
        #expect(TranscriptFind.commandFTarget(meetingOpen: false, shift: false) == .globalSearch)
        #expect(TranscriptFind.commandFTarget(meetingOpen: true, shift: true) == .globalSearch)
        #expect(TranscriptFind.commandFTarget(meetingOpen: false, shift: true) == .globalSearch)
    }

    @Test("an open meeting offers find only when it has a transcript to search")
    func findNeedsATranscript() {
        // Command F is taken from global search only where the find field can answer it, so a
        // meeting being recorded or one with no transcript leaves the shortcut on global search.
        #expect(TranscriptFind.offersFind(status: .completed, transcript: "[10:00:00] Speaker 1: Hello."))
        #expect(TranscriptFind.offersFind(status: .noteOnly, transcript: "[10:00:00] Speaker 1: Hello."))
        #expect(!TranscriptFind.offersFind(status: .recording, transcript: "[10:00:00] Speaker 1: Hello."))
        #expect(!TranscriptFind.offersFind(status: .completed, transcript: ""))
        #expect(!TranscriptFind.offersFind(status: .noteOnly, transcript: ""))
    }
}
