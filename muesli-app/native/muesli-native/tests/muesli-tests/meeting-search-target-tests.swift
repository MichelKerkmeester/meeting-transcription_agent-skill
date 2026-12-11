// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Search Target Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("Meeting search target")
struct MeetingSearchTargetTests {
    @Test("the whole query in the notes lands on its range")
    func fullQueryInNotes() {
        let notes = "Summary\n\nThe launch plan is final."

        #expect(MeetingSearchTarget.locate(query: "launch", notes: notes, transcript: "Nothing here.")
            == .notes(NSRange(location: 13, length: 6)))
        #expect(MeetingSearchTarget.locate(query: "  launch  ", notes: notes, transcript: "Nothing here.")
            == .notes(NSRange(location: 13, length: 6)))
    }

    @Test("the notes win over the transcript when both mention the query")
    func notesWinOverTranscript() {
        let notes = "We agreed on the budget."
        let transcript = "[10:00:00] Speaker 1: The budget is confirmed."

        #expect(MeetingSearchTarget.locate(query: "budget", notes: notes, transcript: transcript)
            == .notes(NSRange(location: 17, length: 6)))
    }

    @Test("a query only in the transcript hands the words to the find bar")
    func fullQueryInTranscript() {
        let transcript = "[10:00:00] Speaker 1: The budget is confirmed."

        #expect(MeetingSearchTarget.locate(query: "confirmed", notes: "We agreed on the plan.", transcript: transcript)
            == .transcript("confirmed"))
    }

    @Test("the longest word of a gone phrase carries the reader to the transcript")
    func longestWordCarriesTheReader() {
        let transcript = "[10:00:00] Speaker 1: The roadmap is settled."

        #expect(MeetingSearchTarget.locate(query: "roadmap launch", notes: "", transcript: transcript)
            == .transcript("roadmap"))
    }

    @Test("matching ignores accents in both the query and the text")
    func matchingIgnoresAccents() {
        #expect(MeetingSearchTarget.locate(query: "Résumé", notes: "Resume review at noon.", transcript: "")
            == .notes(NSRange(location: 0, length: 6)))
    }

    @Test("a query with no word long enough to stand alone finds nothing")
    func shortWordsFindNothing() {
        let notes = "A lot of things came up."

        #expect(MeetingSearchTarget.locate(query: "of a", notes: notes, transcript: "A lot of things came up.")
            == .none)
    }

    @Test("a blank query and text without the words find nothing")
    func blankAndMissingQueriesFindNothing() {
        let notes = "Summary\n\nThe launch plan is final."

        #expect(MeetingSearchTarget.locate(query: "   ", notes: notes, transcript: "Nothing here.") == .none)
        #expect(MeetingSearchTarget.locate(query: "hiring", notes: notes, transcript: "Nothing here.") == .none)
    }
}
