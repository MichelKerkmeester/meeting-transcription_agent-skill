// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Notes Checkbox Tests
// ───────────────────────────────────────────────────────────────
import Testing
@testable import MuesliNativeApp

@Suite("Notes checkbox toggle")
struct MeetingNotesCheckboxTests {

    private let actionItems = "## Action items\n- [ ] Send the deck\n- [x] Book the room"

    @Test("An open checkbox on a line is checked")
    func openCheckboxBecomesChecked() {
        let updated = MeetingNotesCheckbox.toggled(actionItems, line: 1)
        #expect(updated == "## Action items\n- [x] Send the deck\n- [x] Book the room")
    }

    @Test("A checked checkbox on a line is unchecked")
    func checkedCheckboxBecomesOpen() {
        let updated = MeetingNotesCheckbox.toggled(actionItems, line: 2)
        #expect(updated == "## Action items\n- [ ] Send the deck\n- [ ] Book the room")
    }

    @Test("Leading spaces and tabs stay exactly where they were")
    func indentationIsKept() {
        #expect(MeetingNotesCheckbox.toggled("  - [ ] nested", line: 0) == "  - [x] nested")
        #expect(MeetingNotesCheckbox.toggled("\t- [ ] nested", line: 0) == "\t- [x] nested")
    }

    @Test("A checkbox marked with an upper case X is unchecked")
    func upperCaseCheckboxBecomesOpen() {
        #expect(MeetingNotesCheckbox.toggled("- [X] Upper", line: 0) == "- [ ] Upper")
    }

    @Test("A line that is not a checkbox gives no replacement")
    func plainLinesHaveNoReplacement() {
        #expect(MeetingNotesCheckbox.toggled(actionItems, line: 0) == nil)
        #expect(MeetingNotesCheckbox.toggled("- a plain bullet", line: 0) == nil)
        #expect(MeetingNotesCheckbox.toggled("", line: 0) == nil)
    }

    @Test("An index past the last line gives no replacement")
    func indexOutOfRangeHasNoReplacement() {
        #expect(MeetingNotesCheckbox.toggled(actionItems, line: 9) == nil)
        #expect(MeetingNotesCheckbox.toggled(actionItems, line: -1) == nil)
    }

    @Test("Every line other than the toggled one is unchanged")
    func otherLinesAreUnchanged() {
        let source = "## Action items\n- [ ] Send the deck\n- [x] Book the room\n- [ ] Draft the agenda"
        guard let updated = MeetingNotesCheckbox.toggled(source, line: 1) else {
            Issue.record("Expected the checkbox on line 1 to toggle")
            return
        }
        let before = source.components(separatedBy: "\n")
        let after = updated.components(separatedBy: "\n")
        #expect(before.count == after.count)
        for index in before.indices where index != 1 {
            #expect(after[index] == before[index])
        }
    }

    @Test("A line ending keeps its carriage return")
    func carriageReturnIsKept() {
        let source = "- [ ] Send the deck\r\n- [ ] Book the room"
        let updated = MeetingNotesCheckbox.toggled(source, line: 0)
        #expect(updated == "- [x] Send the deck\r\n- [ ] Book the room")
    }
}
