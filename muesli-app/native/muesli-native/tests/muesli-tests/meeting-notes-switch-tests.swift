// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Notes Switch Tests
// ───────────────────────────────────────────────────────────────
import Testing
import MuesliCore
@testable import MuesliNativeApp

@Suite("My notes switch")
struct MeetingNotesSwitchTests {

    private let typedNotes = "Typed during the call"
    private let aiNotes = "## Summary\n- AI point"

    private func makeMeeting(
        title: String = "Weekly Standup",
        startTime: String = "2026-04-14T10:00:00",
        durationSeconds: Double = 1800,
        rawTranscript: String = "[00:00:05] You: Hello everyone\n[00:00:10] Speaker 1: Hi there",
        formattedNotes: String = "## Summary\n- AI point",
        wordCount: Int = 42,
        templateName: String? = "Default",
        templateKind: MeetingTemplateKind? = .builtin,
        status: MeetingStatus = .completed,
        manualNotes: String = "",
        source: MeetingSource = .meeting
    ) -> MeetingRecord {
        MeetingRecord(
            id: 1,
            title: title,
            startTime: startTime,
            durationSeconds: durationSeconds,
            rawTranscript: rawTranscript,
            formattedNotes: formattedNotes,
            wordCount: wordCount,
            folderID: nil,
            status: status,
            manualNotes: manualNotes,
            selectedTemplateName: templateName,
            selectedTemplateKind: templateKind,
            source: source
        )
    }

    @Test("Switch appears for a completed meeting with typed and AI notes")
    func switchAppearsWhenBothNotesOfferAChoice() {
        let meeting = makeMeeting(formattedNotes: aiNotes, manualNotes: typedNotes)
        #expect(MeetingDetailView.offersMyNotesSwitch(for: meeting))
    }

    @Test("Switch hides when the operator typed nothing")
    func switchHidesWithoutTypedNotes() {
        #expect(!MeetingDetailView.offersMyNotesSwitch(for: makeMeeting(formattedNotes: aiNotes)))
        #expect(!MeetingDetailView.offersMyNotesSwitch(for: makeMeeting(formattedNotes: aiNotes, manualNotes: " \n\t ")))
        #expect(!MeetingDetailView.offersMyNotesSwitch(for: makeMeeting(formattedNotes: "", manualNotes: typedNotes)))
    }

    @Test("Switch hides outside a completed meeting")
    func switchHidesOutsideCompletedMeetings() {
        for status in [MeetingStatus.noteOnly, .recording, .processing] {
            let meeting = makeMeeting(status: status, manualNotes: typedNotes)
            #expect(!MeetingDetailView.offersMyNotesSwitch(for: meeting))
        }
    }

    @Test("Switch hides on imported meetings")
    func switchHidesForImportedMeetings() {
        let meeting = makeMeeting(manualNotes: typedNotes, source: .granolaImport)
        #expect(!MeetingDetailView.offersMyNotesSwitch(for: meeting))
    }

    @Test("My notes selection shows the typed notes")
    func typedSelectionUsesManualNotes() {
        let meeting = makeMeeting(formattedNotes: aiNotes, manualNotes: typedNotes)
        #expect(MeetingDetailView.notesContent(for: meeting, showsMyNotes: true) == typedNotes)
        #expect(MeetingDetailView.notesSource(for: meeting, showsMyNotes: true) == .manual)
        #expect(MeetingDetailView.notesExportOverride(for: meeting, showsMyNotes: true) == typedNotes)
        #expect(MeetingDetailView.notesCopyContent(for: meeting, showsMyNotes: true) == typedNotes)
    }

    @Test("AI notes selection shows the summary")
    func summarySelectionUsesAINotes() {
        let meeting = makeMeeting(formattedNotes: aiNotes, manualNotes: typedNotes)
        #expect(MeetingDetailView.notesContent(for: meeting, showsMyNotes: false) == aiNotes)
        #expect(MeetingDetailView.notesSource(for: meeting, showsMyNotes: false) == .summary)
        #expect(MeetingDetailView.notesExportOverride(for: meeting, showsMyNotes: false) == nil)
        #expect(MeetingDetailView.notesCopyContent(for: meeting, showsMyNotes: false) == aiNotes)
    }

    @Test("My notes selection is ignored when the switch is not offered")
    func unofferedSwitchKeepsTheSummary() {
        let meeting = makeMeeting(formattedNotes: aiNotes)
        #expect(MeetingDetailView.notesContent(for: meeting, showsMyNotes: true) == aiNotes)
        #expect(MeetingDetailView.notesSource(for: meeting, showsMyNotes: true) == .summary)
        #expect(MeetingDetailView.notesExportOverride(for: meeting, showsMyNotes: true) == nil)
        #expect(MeetingDetailView.notesCopyContent(for: meeting, showsMyNotes: true) == aiNotes)
    }
}
