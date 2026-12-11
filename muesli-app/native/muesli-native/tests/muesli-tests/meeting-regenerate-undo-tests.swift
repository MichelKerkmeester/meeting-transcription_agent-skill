// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Regenerate Undo Tests
// ───────────────────────────────────────────────────────────────
import Testing
@testable import MuesliNativeApp

@Suite("Regenerate undo")
struct MeetingRegenerateUndoTests {

    @Test("Captured notes come back for the same meeting")
    func restoresCapturedNotes() {
        var undo = MeetingRegenerateUndo()
        undo.capture(meetingID: 1, notes: "old")
        #expect(undo.restorableNotes(for: 1, currentNotes: "new") == "old")
    }

    @Test("Notes of another meeting are not offered")
    func ignoresOtherMeetings() {
        var undo = MeetingRegenerateUndo()
        undo.capture(meetingID: 1, notes: "old")
        #expect(undo.restorableNotes(for: 2, currentNotes: "new") == nil)
    }

    @Test("Nothing is offered when the notes did not change")
    func skipsUnchangedNotes() {
        var undo = MeetingRegenerateUndo()
        undo.capture(meetingID: 1, notes: "old")
        #expect(undo.restorableNotes(for: 1, currentNotes: "old") == nil)
    }

    @Test("Blank notes leave nothing to restore")
    func skipsBlankNotes() {
        var undo = MeetingRegenerateUndo()
        undo.capture(meetingID: 1, notes: "   ")
        #expect(undo.restorableNotes(for: 1, currentNotes: "new") == nil)
    }

    @Test("A second capture replaces the first")
    func replacesEarlierNotes() {
        var undo = MeetingRegenerateUndo()
        undo.capture(meetingID: 1, notes: "old")
        undo.capture(meetingID: 1, notes: "newer")
        #expect(undo.restorableNotes(for: 1, currentNotes: "newest") == "newer")
    }

    @Test("Clearing leaves nothing to restore")
    func clearDropsNotes() {
        var undo = MeetingRegenerateUndo()
        undo.capture(meetingID: 1, notes: "old")
        undo.clear()
        #expect(undo.restorableNotes(for: 1, currentNotes: "new") == nil)
    }
}
