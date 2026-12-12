// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Detail Chrome Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

// MARK: - 1. HELPERS
private enum DetailFixture {
    static func state(
        _ status: MeetingStatus = .completed,
        mode: MeetingDocumentMode = .notes,
        configure: (inout MeetingDetailChromeState) -> Void = { _ in }
    ) -> MeetingDetailChromeState {
        var state = MeetingDetailChromeState(status: status, documentMode: mode)
        configure(&state)
        return state
    }

    static func item(_ id: MeetingDetailActionItem.ID, in state: MeetingDetailChromeState) -> MeetingDetailActionItem? {
        MeetingDetailActionLogic.groups(state).flatMap(\.items).first { $0.id == id }
    }

    static func meeting(
        _ id: Int64,
        start: Date,
        minutes: Double = 30,
        status: MeetingStatus = .completed,
        savedRecordingPath: String? = nil
    ) -> MeetingRecord {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return MeetingRecord(
            id: id, title: "Meeting \(id)", startTime: formatter.string(from: start), durationSeconds: minutes * 60,
            rawTranscript: "", formattedNotes: "", wordCount: 0, folderID: nil,
            savedRecordingPath: savedRecordingPath, status: status
        )
    }
}

// MARK: - 2. PRIMARY ACTION
@Suite("Meeting detail primary action")
struct MeetingDetailPrimaryActionTests {
    @Test("Return copies the notes on Notes and the transcript on Transcript")
    func copiesWhatIsShown() {
        #expect(MeetingDetailPrimaryAction.resolve(DetailFixture.state(mode: .notes)) == .copyNotes)
        #expect(MeetingDetailPrimaryAction.resolve(DetailFixture.state(mode: .transcript)) == .copyTranscript)
        #expect(MeetingDetailPrimaryAction.copyNotes.label == "Copy notes")
        #expect(MeetingDetailPrimaryAction.copyTranscript.label == "Copy transcript")
    }

    @Test("A resumable meeting still copies on Return; resuming takes its own key")
    func resumeNeverTakesReturn() {
        let state = DetailFixture.state { $0.canResume = true }
        #expect(MeetingDetailPrimaryAction.resolve(state) == .copyNotes)
        #expect(DetailFixture.item(.resume, in: state)?.shortcut == MeetingDetailShortcuts.resume)
    }

    @Test("Pages that show the notes editor copy the notes, whatever the switch held before")
    func editorPagesCopyNotes() {
        for status in [MeetingStatus.recording, .processing, .noteOnly, .failed] {
            #expect(MeetingDetailPrimaryAction.resolve(DetailFixture.state(status, mode: .transcript)) == .copyNotes)
        }
    }
}

// MARK: - 3. ACTION PANEL CONTENTS
@Suite("Meeting detail action panel")
struct MeetingDetailActionPanelTests {
    @Test("A finished meeting lists every former header action, Delete last")
    func finishedMeeting() {
        let state = DetailFixture.state {
            $0.canResume = true
            $0.hasSavedRecording = true
            $0.canRetranscribe = true
            $0.hasFolders = true
        }
        let ids = MeetingDetailActionLogic.ids(state)
        #expect(ids == [
            .copy, .notes, .transcript, .ask,
            .resume, .followUp, .playPause,
            .export, .regenerate, .regenerateWith, .template, .retranscribe, .edit,
            .rename, .move, .people, .showRecording,
            .delete,
        ])
        let delete = DetailFixture.item(.delete, in: state)
        #expect(delete?.isDestructive == true && delete?.shortcut == MeetingDetailShortcuts.delete)
        #expect(DetailFixture.item(.move, in: state)?.shortcut == MeetingsBottomEdge.moveShortcut)
        #expect(DetailFixture.item(.regenerate, in: state)?.shortcut == MeetingDetailShortcuts.regenerate)
        #expect(DetailFixture.item(.export, in: state)?.opensPage == true)
        #expect(DetailFixture.item(.notes, in: state)?.isEnabled == false)
        #expect(DetailFixture.item(.transcript, in: state)?.isEnabled == true)
    }

    @Test("A live recording offers its controls, keeps Stop for the menu and gives Mark the move key")
    func liveRecording() {
        let state = DetailFixture.state(.recording) {
            $0.isCapturing = true
            $0.canRecordScreen = true
            $0.canDelete = false
        }
        let ids = MeetingDetailActionLogic.ids(state)
        #expect(ids == [
            .copy, .ask,
            .stopRecording, .pauseRecording, .markMoment, .recordScreen, .discardRecording,
            .template,
            .rename, .move, .people,
            .delete,
        ])
        #expect(DetailFixture.item(.stopRecording, in: state)?.shortcutIsMenuOwned == true)
        let mark = DetailFixture.item(.markMoment, in: state)
        #expect(mark?.shortcut == MeetingDetailShortcuts.mark && mark?.shortcutIsMenuOwned == false)
        // Mark holds Shift-Command-M during a recording, so Move shows no key.
        #expect(DetailFixture.item(.move, in: state)?.shortcut == nil)
        let sections = MeetingDetailActionLogic.groups(state).map { group in
            MuesliActionSection(id: group.id, actions: group.items.map {
                MuesliAction(id: $0.id.rawValue, title: $0.title, symbol: $0.symbol, shortcut: $0.shortcut,
                             isEnabled: $0.isEnabled, shortcutIsMenuOwned: $0.shortcutIsMenuOwned)
            })
        }
        #expect(MuesliActionPanelLogic.action(for: MeetingDetailShortcuts.mark, in: sections)?.id == "markMoment")
        #expect(MuesliActionPanelLogic.action(for: MeetingDetailShortcuts.stop, in: sections) == nil)
        #expect(DetailFixture.item(.delete, in: state)?.isEnabled == false)
        #expect(DetailFixture.item(.pauseRecording, in: state)?.title == "Pause recording")
        let paused = DetailFixture.state(.recording) { $0.isCapturing = true; $0.isPaused = true }
        #expect(DetailFixture.item(.pauseRecording, in: paused)?.title == "Resume recording")
    }

    @Test("A recording that is still preparing cannot be stopped, paused or marked yet")
    func preparingRecording() {
        let state = DetailFixture.state(.recording) { $0.isCapturing = false; $0.isPreparing = true }
        #expect(DetailFixture.item(.stopRecording, in: state)?.isEnabled == false)
        #expect(DetailFixture.item(.pauseRecording, in: state)?.isEnabled == false)
        #expect(DetailFixture.item(.markMoment, in: state) == nil)
        #expect(DetailFixture.item(.template, in: state)?.isEnabled == false)
    }

    @Test("A processing meeting has nothing to export or regenerate yet")
    func processingMeeting() {
        let ids = MeetingDetailActionLogic.ids(DetailFixture.state(.processing))
        #expect(ids == [.copy, .ask, .rename, .move, .people, .delete])
    }

    @Test("Regenerate waits for a configured provider and turns into Apply template when one is chosen")
    func regenerateStates() {
        #expect(DetailFixture.item(.regenerate, in: DetailFixture.state { $0.canSummarize = false })?.isEnabled == false)
        #expect(DetailFixture.item(.regenerate, in: DetailFixture.state { $0.isSummarizing = true })?.isEnabled == false)
        #expect(DetailFixture.item(.regenerate, in: DetailFixture.state { $0.hasPendingTemplate = true })?.title == "Apply template")
        #expect(DetailFixture.item(.applyRestore, in: DetailFixture.state { $0.hasRestorableNotes = true }) != nil)
        #expect(DetailFixture.item(.regenerate, in: DetailFixture.state { $0.isGranolaImport = true }) == nil)
    }

    @Test("Edit follows the switch and reads Done while an edit is open")
    func editTitles() {
        #expect(DetailFixture.item(.edit, in: DetailFixture.state(mode: .notes))?.title == "Edit notes")
        #expect(DetailFixture.item(.edit, in: DetailFixture.state(mode: .transcript))?.title == "Edit transcript")
        let editing = DetailFixture.state { $0.isEditing = true }
        #expect(DetailFixture.item(.edit, in: editing)?.title == "Done editing")
        #expect(DetailFixture.item(.resume, in: DetailFixture.state { $0.canResume = true; $0.isEditing = true })?.isEnabled == false)
    }

    @Test("Every shortcut is listed once on the page")
    func shortcutsAreUnique() {
        let state = DetailFixture.state {
            $0.canResume = true
            $0.hasSavedRecording = true
            $0.canRetranscribe = true
        }
        let shortcuts = MeetingDetailActionLogic.groups(state).flatMap(\.items).compactMap(\.shortcut)
        #expect(Set(shortcuts).count == shortcuts.count)
    }
}

// MARK: - 4. KEYS
@Suite("Meeting detail keys")
@MainActor
struct MeetingDetailKeyTests {
    @Test("Escape goes back only when no text input holds the keyboard")
    func escapeGoesBack() {
        #expect(MeetingDetailKeyLogic.outcome(for: .escape, focus: .none, chatOpen: false, canGoBack: true) == .back)
        #expect(MeetingDetailKeyLogic.outcome(for: .escape, focus: .singleLineField, chatOpen: false, canGoBack: true) == .ignore)
        #expect(MeetingDetailKeyLogic.outcome(for: .escape, focus: .none, chatOpen: false, canGoBack: false) == .ignore)
    }

    @Test("Escape closes the composer panel before it goes back")
    func escapeClosesComposerFirst() {
        #expect(MeetingDetailKeyLogic.outcome(for: .escape, focus: .none, chatOpen: true, canGoBack: true) == .closeChat)
        #expect(MeetingDetailKeyLogic.outcome(for: .escape, focus: .singleLineField, chatOpen: true, canGoBack: true) == .closeChat)
    }

    @Test("Return copies from the page, never from a field")
    func returnRunsPrimary() {
        #expect(MeetingDetailKeyLogic.outcome(for: .activate, focus: .none, chatOpen: false, canGoBack: true) == .runPrimary)
        #expect(MeetingDetailKeyLogic.outcome(for: .activate, focus: .singleLineField, chatOpen: false, canGoBack: true) == .ignore)
        #expect(MeetingDetailKeyLogic.outcome(for: .moveDown, focus: .none, chatOpen: false, canGoBack: true) == .ignore)
    }

    @Test("Command-J reaches the composer from the notes editor; the other keys stay with the editor")
    func editorKeys() {
        let ask = MeetingsBottomEdge.askShortcut
        #expect(MeetingDetailKeyLogic.outcome(for: .shortcut(ask), focus: .multiLineEditor, chatOpen: false, canGoBack: true) == .toggleChat)
        let regenerate = MeetingDetailShortcuts.regenerate
        #expect(MeetingDetailKeyLogic.outcome(for: .shortcut(regenerate), focus: .multiLineEditor, chatOpen: false, canGoBack: true) == .ignore)
        #expect(MeetingDetailKeyLogic.outcome(for: .shortcut(regenerate), focus: .none, chatOpen: false, canGoBack: true) == .action(regenerate))
        #expect(MeetingDetailKeyLogic.outcome(for: .shortcut(MeetingsBottomEdge.actionsShortcut), focus: .none,
                                              chatOpen: false, canGoBack: true) == .toggleActions)
    }

    @Test("Mark reaches a live recording from inside its notes editor, and nowhere else")
    func markWhileTyping() {
        let mark = MeetingDetailShortcuts.mark
        let live = MeetingDetailKeyLogic.editorShortcuts(isLive: true)
        #expect(MeetingDetailKeyLogic.outcome(for: .shortcut(mark), focus: .multiLineEditor, chatOpen: false,
                                              canGoBack: true, editorShortcuts: live) == .action(mark))
        #expect(MuesliKeyRouting.command(for: mark, focus: .multiLineEditor, menuOwnsShortcut: false,
                                         editorShortcuts: live) == .shortcut(mark))
        #expect(MeetingDetailKeyLogic.outcome(for: .shortcut(mark), focus: .multiLineEditor, chatOpen: false, canGoBack: true,
                                              editorShortcuts: MeetingDetailKeyLogic.editorShortcuts(isLive: false)) == .ignore)
    }

    @Test("The page keys are free in the app menu; Command-1 and Command-2 stay with the View menu")
    func pageKeysAvoidTheMenuBar() {
        let menu = AppDelegate().standardMenus().mainMenu
        for shortcut in MeetingDetailShortcuts.pageShortcuts {
            #expect(!shortcut.isOwned(by: menu), "\(shortcut.label) belongs to a menu item")
        }
        #expect(MuesliShortcut("1", .command).isOwned(by: menu))
        #expect(MuesliShortcut("2", .command).isOwned(by: menu))
        #expect(MeetingDetailShortcuts.stop.isOwned(by: menu))
        #expect(Set(MeetingDetailShortcuts.pageShortcuts).count == MeetingDetailShortcuts.pageShortcuts.count)
        #expect(MeetingDetailShortcuts.notes.label == "⌥⌘1")
        #expect(MeetingDetailShortcuts.copy.label == "⇧⌘C")
    }
}

// MARK: - 5. HEADER
@Suite("Meeting detail header")
struct MeetingDetailHeaderTests {
    @Test("The crumb names where the back step goes")
    func crumb() {
        #expect(MeetingDetailHeaderLogic.crumb(forBackLabel: "Back to Meetings") == "Meetings")
        #expect(MeetingDetailHeaderLogic.crumb(forBackLabel: "Back to Timeline") == "Timeline")
        #expect(MeetingDetailHeaderLogic.crumb(forBackLabel: "") == "Meetings")
    }

    @Test("The meta line reads date, length and up to two people")
    func metaLine() {
        let line = MeetingDetailHeaderLogic.metaLine(
            startTime: "2026-12-11T09:00:00Z", durationSeconds: 25 * 60, showsDuration: true,
            isGranolaImport: false, people: ["Avery Quinn", "Jordan Vale", "Sam Ortega"],
            locale: Locale(identifier: "en_GB"), timeZone: TimeZone(identifier: "UTC")!
        )
        let parts = line.components(separatedBy: " · ")
        #expect(parts.count == 3)
        #expect(parts[0].contains("9:00"))
        #expect(parts[1] == "25 min")
        #expect(parts[2] == "Avery Quinn, Jordan Vale +1")
    }

    @Test("A live meeting and an import leave the length out, and nobody added leaves people out")
    func metaLineWithoutParts() {
        let live = MeetingDetailHeaderLogic.metaLine(
            startTime: "2026-12-11T09:00:00Z", durationSeconds: 600, showsDuration: false,
            isGranolaImport: false, people: [], locale: Locale(identifier: "en_GB"), timeZone: TimeZone(identifier: "UTC")!
        )
        #expect(!live.contains("·"))
        let imported = MeetingDetailHeaderLogic.metaLine(
            startTime: "2026-12-11T09:00:00Z", durationSeconds: 600, showsDuration: true,
            isGranolaImport: true, people: ["Avery Quinn"], locale: Locale(identifier: "en_GB"), timeZone: TimeZone(identifier: "UTC")!
        )
        #expect(imported.hasPrefix("Created "))
        #expect(imported.hasSuffix(" · Avery Quinn"))
        #expect(MeetingDetailHeaderLogic.peopleSummary(["  ", "Avery Quinn"]) == "Avery Quinn")
    }
}

// MARK: - 6. COMPOSER PANEL
@Suite("Meetings composer panel")
struct MeetingsComposerPanelTests {
    @Test("A meeting page gives the bottom edge to the action bar from every screen that opens it")
    func documentOwnsTheBar() {
        for tab in [DashboardTab.meetings, .timeline, .settings] {
            let closed = MeetingsBottomEdge.layout(tab: tab, navigation: .document(1), searchActive: false,
                                                   showsPeople: false, chatPanelOpen: false, documentOpen: true)
            #expect(closed == (.collapsed, true))
            let open = MeetingsBottomEdge.layout(tab: tab, navigation: .document(1), searchActive: false,
                                                 showsPeople: false, chatPanelOpen: true, documentOpen: true)
            #expect(open == (.panel, true))
        }
    }

    @Test("The opened composer floats over the page and only the docked one takes room")
    func panelFloats() {
        #expect(MeetingsBottomEdge.Composer.panel.floats)
        #expect(!MeetingsBottomEdge.Composer.panel.takesPageSpace)
        #expect(!MeetingsBottomEdge.Composer.collapsed.takesPageSpace)
        #expect(MeetingsBottomEdge.Composer.docked.takesPageSpace)
        #expect(!MeetingsBottomEdge.Composer.docked.floats)
    }

    @Test("Closing the panel folds the one composer away and keeps its draft")
    @MainActor
    func closeKeepsTheComposer() {
        let chrome = MeetingsListChrome()
        chrome.toggleChatPanel()
        let focus = chrome.chatFocusRequest
        chrome.closeChatPanel()
        #expect(!chrome.chatPanelOpen && chrome.chatFocusRequest == focus)
        // Folded, not removed: the same composer instance holds the draft between openings.
        let list = MeetingsBottomEdge.layout(tab: .meetings, navigation: .browser, searchActive: false,
                                             showsPeople: false, chatPanelOpen: false)
        let page = MeetingsBottomEdge.layout(tab: .meetings, navigation: .document(1), searchActive: false,
                                             showsPeople: false, chatPanelOpen: false, documentOpen: true)
        #expect(list.composer == .collapsed && page.composer == .collapsed)
    }
}

// MARK: - 7. PANEL STATE
@Suite("Muesli action panel state")
struct MuesliActionPanelStateTests {
    private var root: [MuesliActionSection] {
        [MuesliActionSection(id: "main", actions: [
            MuesliAction(id: "copy", title: "Copy notes", symbol: "doc.on.doc"),
            MuesliAction(id: "move", title: "Move to folder…", symbol: "folder", children: [
                MuesliActionSection(id: "folders", actions: [
                    MuesliAction(id: "folder-1", title: "Clients", symbol: "folder"),
                ]),
            ]),
            MuesliAction(id: "off", title: "Disabled", symbol: "xmark", isEnabled: false),
        ])]
    }

    @Test("An action with choices opens a page, Escape steps back, then closes")
    func pagesAndBack() {
        var panel = MuesliActionPanelState()
        panel.open()
        let move = MuesliActionPanelLogic.flattened(root)[1]
        #expect(panel.run(move) == nil)
        #expect(panel.isOpen && panel.pageTitle == "Move to folder")
        #expect(panel.visibleSections(root: root).flatMap(\.actions).map(\.id) == ["folder-1"])
        panel.back()
        #expect(panel.isOpen && panel.pageTitle == nil)
        panel.back()
        #expect(!panel.isOpen)
    }

    @Test("Running a plain action closes the panel and hands it back; a disabled one does nothing")
    func runCloses() {
        var panel = MuesliActionPanelState()
        panel.open()
        let actions = MuesliActionPanelLogic.flattened(root)
        #expect(panel.run(actions[2]) == nil && panel.isOpen)
        #expect(panel.run(actions[0])?.id == "copy")
        #expect(!panel.isOpen)
    }

    @Test("The selection starts on the first action that can run and skips disabled ones")
    func selection() {
        var panel = MuesliActionPanelState()
        panel.open()
        #expect(panel.selectedID(root: root) == "copy")
        panel.move(by: 1, root: root)
        #expect(panel.selectedID(root: root) == "move")
        panel.move(by: 1, root: root)
        #expect(panel.selectedID(root: root) == "move")
        panel.query = "zzz"
        #expect(panel.selectedID(root: root) == nil)
    }
}

// MARK: - 8. MEETINGS LIST GAPS
@Suite("Meetings list today and rows")
struct MeetingsListGapTests {
    @Test("The band shows on the library, in a folder with meetings today, and hides during a search")
    func bandScope() {
        #expect(MeetingsListLogic.todayBandScope(selectedFolderID: nil, query: "") == .library)
        #expect(MeetingsListLogic.todayBandScope(selectedFolderID: 4, query: "  ") == .folder)
        #expect(MeetingsListLogic.todayBandScope(selectedFolderID: nil, query: "plan") == .hidden)
        #expect(MeetingsListLogic.todayBandScope(selectedFolderID: 4, query: "plan") == .hidden)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_765_447_200)
        let event = UnifiedCalendarEvent(id: "e1", title: "Review", startDate: now.addingTimeInterval(3_600),
                                         endDate: now.addingTimeInterval(5_400), isAllDay: false, source: .eventKit)
        let empty = TodayOverviewLogic.overview(meetings: [], upcoming: TodayBandScope.folder.events([event]),
                                                now: now, calendar: calendar)
        #expect(TodayBandScope.folder.events([event]).isEmpty)
        #expect(!TodayBandScope.folder.shows(empty))
        #expect(TodayBandScope.library.shows(empty))
        let busy = TodayOverviewLogic.overview(meetings: [DetailFixture.meeting(1, start: now.addingTimeInterval(-3_600))],
                                               upcoming: [], now: now, calendar: calendar)
        #expect(TodayBandScope.folder.shows(busy))
        #expect(!TodayBandScope.hidden.shows(busy))
    }

    @Test("A row with a saved recording carries a gray recording symbol")
    func savedRecordingAccessory() {
        let start = Date(timeIntervalSince1970: 1_765_447_200)
        let saved = DetailFixture.meeting(1, start: start, savedRecordingPath: "/tmp/synthetic.wav")
        let accessories = MeetingsListLogic.accessories(for: saved, folderName: nil,
                                                        locale: Locale(identifier: "en_GB"), timeZone: TimeZone(identifier: "UTC")!)
        #expect(accessories == [.symbol("speaker.wave.2", label: "Saved recording"), .text("10:00"), .text("30 min")])
        let blank = DetailFixture.meeting(2, start: start, savedRecordingPath: "  ")
        #expect(!MeetingsListLogic.hasSavedRecording(blank))
    }

    @Test("An upcoming card follows the join default, and keeps only its non-recording part while recording")
    func eventPrimary() {
        for action in MeetingJoinDefaultAction.allCases {
            #expect(TodayEventPrimary.resolve(hasMeetingURL: true, joinDefault: action, isRecordingBusy: false) == .join(action))
        }
        #expect(TodayEventPrimary.resolve(hasMeetingURL: true, joinDefault: .joinAndRecord, isRecordingBusy: true) == .join(.joinOnly))
        #expect(TodayEventPrimary.resolve(hasMeetingURL: true, joinDefault: .joinOnly, isRecordingBusy: true) == .join(.joinOnly))
        #expect(TodayEventPrimary.resolve(hasMeetingURL: true, joinDefault: .recordOnly, isRecordingBusy: true) == .addToMeetings)
        #expect(TodayEventPrimary.resolve(hasMeetingURL: false, joinDefault: .joinAndRecord, isRecordingBusy: false) == .addToMeetings)
        #expect(TodayEventPrimary.addToMeetings.label == "Add to meetings")
        #expect(TodayEventPrimary.join(.joinOnly).label == "Join Only")
    }

    @Test("While recording, the panel offers no join action that would start a second recording")
    func eventAlternatives() {
        #expect(TodayEventPrimary.alternatives(hasMeetingURL: true, joinDefault: .joinAndRecord, isRecordingBusy: true).isEmpty)
        #expect(TodayEventPrimary.alternatives(hasMeetingURL: true, joinDefault: .recordOnly, isRecordingBusy: true) == [.joinOnly])
        #expect(TodayEventPrimary.alternatives(hasMeetingURL: true, joinDefault: .joinAndRecord, isRecordingBusy: false)
                == [.joinOnly, .recordOnly])
        #expect(TodayEventPrimary.alternatives(hasMeetingURL: false, joinDefault: .joinAndRecord, isRecordingBusy: false).isEmpty)
    }
}
