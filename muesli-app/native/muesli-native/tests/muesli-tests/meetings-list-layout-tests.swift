// ───────────────────────────────────────────────────────────────
// MODULE: Meetings List Layout Tests
// ───────────────────────────────────────────────────────────────
import AppKit
import Foundation
import MuesliCore
import Testing
@testable import MuesliNativeApp

// MARK: - 1. HELPERS
private enum ListFixture {
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return calendar
    }

    /// 11 December 2026, 10:30 in Amsterdam.
    static var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: 11, hour: 10, minute: 30))!
    }

    static func date(day: Int = 11, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    static func meeting(
        _ id: Int64,
        _ title: String,
        start: Date,
        minutes: Double = 30,
        status: MeetingStatus = .completed,
        calendarEventID: String? = nil
    ) -> MeetingRecord {
        MeetingRecord(
            id: id, title: title, startTime: iso(start), durationSeconds: minutes * 60,
            rawTranscript: "", formattedNotes: "", wordCount: 0, folderID: nil,
            calendarEventID: calendarEventID, status: status
        )
    }

    static func event(_ id: String, _ title: String, start: Date, minutes: Double = 30, url: Bool = true) -> UnifiedCalendarEvent {
        UnifiedCalendarEvent(
            id: id, title: title, startDate: start, endDate: start.addingTimeInterval(minutes * 60),
            isAllDay: false, source: .eventKit,
            meetingURL: url ? URL(string: "https://meet.example.com/abc") : nil
        )
    }
}

// MARK: - 2. SELECTION
@Suite("Muesli list selection")
struct MuesliListSelectionTests {
    @Test("Up and down move one step and stop at either end")
    func movesAndClamps() {
        let order = ["a", "b", "c"]
        #expect(MuesliListSelection.moved("a", in: order, by: 1) == "b")
        #expect(MuesliListSelection.moved("c", in: order, by: 1) == "c")
        #expect(MuesliListSelection.moved("a", in: order, by: -1) == "a")
        #expect(MuesliListSelection.moved(nil, in: order, by: 1) == "a")
        #expect(MuesliListSelection.moved(nil, in: order, by: -1) == "c")
        #expect(MuesliListSelection.moved("a", in: [String](), by: 1) == nil)
    }

    @Test("The selection survives a refresh, and a removed item hands it to its neighbour")
    func survivesRefresh() {
        let before = ["a", "b", "c", "d"]
        #expect(MuesliListSelection.reconciled("c", previousOrder: before, newOrder: ["x", "a", "b", "c", "d"]) == "c")
        #expect(MuesliListSelection.reconciled("c", previousOrder: before, newOrder: ["a", "b", "d"]) == "d")
        #expect(MuesliListSelection.reconciled("d", previousOrder: before, newOrder: ["a", "b"]) == "b")
        #expect(MuesliListSelection.reconciled("d", previousOrder: before, newOrder: []) == nil)
    }

    @Test("The Today band is the first section of the selection, then the rows in display order")
    func todayCardsComeFirst() {
        let calendar = ListFixture.calendar
        let today = TodayOverviewLogic.overview(
            meetings: [ListFixture.meeting(1, "Standup", start: ListFixture.date(hour: 9))],
            upcoming: [ListFixture.event("e1", "Review", start: ListFixture.date(hour: 14))],
            now: ListFixture.now, calendar: calendar
        )
        let groups = MeetingBrowserLogic.dayGroups(
            [ListFixture.meeting(1, "Standup", start: ListFixture.date(hour: 9)),
             ListFixture.meeting(2, "Older", start: ListFixture.date(day: 9, hour: 9))],
            now: ListFixture.now, calendar: calendar
        )
        let order = MeetingsListLogic.order(today: today, groups: groups)
        #expect(order == [.today(.meeting(1)), .today(.event("e1")), .meeting(1), .meeting(2)])
        #expect(MeetingsListLogic.effectiveSelection(nil, order: order) == .meeting(1))
        #expect(MeetingsListLogic.effectiveSelection(.meeting(2), order: order) == .meeting(2))
        #expect(MeetingsListLogic.effectiveSelection(.meeting(99), order: order) == .meeting(1))
        #expect(MeetingsListLogic.effectiveSelection(nil, order: [.today(.event("e1"))]) == .today(.event("e1")))
        #expect(MeetingsListLogic.firstTodayItem(in: order) == .today(.meeting(1)))
        #expect(MeetingsListLogic.firstTodayItem(in: [.meeting(1)]) == nil)
    }
}

// MARK: - 3. KEY ROUTING
@Suite("Muesli key routing")
@MainActor
struct MuesliKeyRoutingTests {
    @Test("Arrows, return and escape drive the list from the search field and from no field")
    func listKeys() {
        for focus in [MuesliKeyRouting.Focus.none, .singleLineField] {
            #expect(MuesliKeyRouting.command(for: .downArrow, focus: focus, menuOwnsShortcut: false) == .moveDown)
            #expect(MuesliKeyRouting.command(for: .upArrow, focus: focus, menuOwnsShortcut: false) == .moveUp)
            #expect(MuesliKeyRouting.command(for: .returnKey, focus: focus, menuOwnsShortcut: false) == .activate)
            #expect(MuesliKeyRouting.command(for: .escape, focus: focus, menuOwnsShortcut: false) == .escape)
        }
    }

    @Test("Typing and editing keys stay with the field")
    func typingStaysInField() {
        #expect(MuesliKeyRouting.command(for: MuesliShortcut("a"), focus: .singleLineField, menuOwnsShortcut: false) == nil)
        #expect(MuesliKeyRouting.command(for: MuesliShortcut("a", .shift), focus: .singleLineField, menuOwnsShortcut: false) == nil)
        #expect(MuesliKeyRouting.command(for: MuesliShortcut(key: .delete, .command), focus: .singleLineField, menuOwnsShortcut: false) == nil)
        let move = MuesliShortcut("m", [.command, .shift])
        #expect(MuesliKeyRouting.command(for: move, focus: .singleLineField, menuOwnsShortcut: false) == .shortcut(move))
    }

    @Test("The chat composer keeps every key except the one that closes it")
    func composerKeepsKeys() {
        let ask = MeetingsBottomEdge.askShortcut
        #expect(MuesliKeyRouting.command(for: .returnKey, focus: .multiLineEditor, menuOwnsShortcut: false) == nil)
        #expect(MuesliKeyRouting.command(for: .downArrow, focus: .multiLineEditor, menuOwnsShortcut: false) == nil)
        #expect(MuesliKeyRouting.command(for: MeetingsBottomEdge.actionsShortcut, focus: .multiLineEditor,
                                         menuOwnsShortcut: false, editorShortcuts: [ask]) == nil)
        #expect(MuesliKeyRouting.command(for: ask, focus: .multiLineEditor,
                                         menuOwnsShortcut: false, editorShortcuts: [ask]) == .shortcut(ask))
    }

    @Test("A key a menu item owns is never taken")
    func menuKeysAreLeftAlone() {
        let stop = MeetingsBottomEdge.stopShortcut
        #expect(MuesliKeyRouting.command(for: stop, focus: .none, menuOwnsShortcut: true) == nil)
    }

    @Test("The Meetings list keys are free in the app menu, and Stop's key belongs to it")
    func listShortcutsAvoidTheMenuBar() {
        let menu = AppDelegate().standardMenus().mainMenu
        for shortcut in MeetingsBottomEdge.listShortcuts {
            #expect(!shortcut.isOwned(by: menu), "\(shortcut.label) belongs to a menu item")
        }
        #expect(MeetingsBottomEdge.stopShortcut.isOwned(by: menu))
        #expect(MeetingsBottomEdge.listShortcuts.contains(MeetingsBottomEdge.todayShortcut))
        #expect(MuesliShortcut("z", [.command, .shift]).isOwned(by: menu))
        #expect(!MuesliShortcut("z", [.command, .option]).isOwned(by: menu))
    }

    @Test("A key press reads as the shortcut it shows")
    func readsKeyPresses() {
        #expect(MuesliShortcut(keyCode: 125, characters: nil, flags: [.function, .numericPad]) == .downArrow)
        #expect(MuesliShortcut(keyCode: 36, characters: "\r", flags: []) == .returnKey)
        #expect(MuesliShortcut(keyCode: 46, characters: "M", flags: [.command, .shift]) == MeetingsBottomEdge.moveShortcut)
        #expect(MeetingsBottomEdge.moveShortcut.label == "⇧⌘M")
        #expect(MeetingsBottomEdge.deleteShortcut.label == "⌃X")
    }
}

// MARK: - 4. ACTION PANEL
@Suite("Muesli action panel")
struct MuesliActionPanelTests {
    private var sections: [MuesliActionSection] {
        [
            MuesliActionSection(id: "meeting", title: "Meeting", actions: [
                MuesliAction(id: "open", title: "Open meeting", symbol: "arrow.up.right.square", shortcut: .returnKey),
                MuesliAction(id: "move", title: "Move to folder…", symbol: "folder", shortcut: MeetingsBottomEdge.moveShortcut),
                MuesliAction(id: "stop", title: "Stop recording", symbol: "stop.fill",
                             shortcut: MeetingsBottomEdge.stopShortcut, shortcutIsMenuOwned: true),
                MuesliAction(id: "delete", title: "Delete meeting…", symbol: "trash",
                             shortcut: MeetingsBottomEdge.deleteShortcut, role: .destructive, isEnabled: false),
            ]),
            MuesliActionSection(id: "screen", title: "Meetings", actions: [
                MuesliAction(id: "new", title: "New meeting", symbol: "plus", shortcut: MeetingsBottomEdge.newMeetingShortcut),
                MuesliAction(id: "import", title: "Import audio file…", symbol: "square.and.arrow.down"),
            ]),
        ]
    }

    @Test("Typing filters by every word, keeps section order and drops empty sections")
    func filters() {
        let meeting = MuesliActionPanelLogic.filtered(sections, query: "MEETING")
        #expect(meeting.map(\.id) == ["meeting", "screen"])
        #expect(MuesliActionPanelLogic.flattened(meeting).map(\.id) == ["open", "delete", "new"])

        let folder = MuesliActionPanelLogic.filtered(sections, query: "to fold")
        #expect(folder.map(\.id) == ["meeting"])
        #expect(MuesliActionPanelLogic.flattened(folder).map(\.id) == ["move"])

        #expect(MuesliActionPanelLogic.filtered(sections, query: "zzz").isEmpty)
        #expect(MuesliActionPanelLogic.filtered(sections, query: "  ").count == 2)
    }

    @Test("A shortcut runs its enabled action, never a disabled one or one a menu owns")
    func shortcutsMatch() {
        #expect(MuesliActionPanelLogic.action(for: MeetingsBottomEdge.moveShortcut, in: sections)?.id == "move")
        #expect(MuesliActionPanelLogic.action(for: MeetingsBottomEdge.deleteShortcut, in: sections) == nil)
        #expect(MuesliActionPanelLogic.action(for: MeetingsBottomEdge.stopShortcut, in: sections) == nil)
    }

    @Test("The panel selection skips disabled actions")
    func selectionSkipsDisabled() {
        #expect(MuesliActionPanelLogic.firstEnabledID(in: sections) == "open")
        #expect(MuesliActionPanelLogic.moved("stop", in: sections, by: 1) == "new")
        #expect(MuesliActionPanelLogic.moved("new", in: sections, by: -1) == "stop")
    }
}

// MARK: - 5. TODAY BAND
@Suite("Today overview")
struct TodayOverviewTests {
    @Test("Recorded, live and upcoming meetings of today in time order, with the count line")
    func groupsTheDay() {
        let overview = TodayOverviewLogic.overview(
            meetings: [
                ListFixture.meeting(1, "Design review", start: ListFixture.date(hour: 9), status: .completed),
                ListFixture.meeting(2, "Budget", start: ListFixture.date(hour: 8), status: .processing),
                ListFixture.meeting(3, "Launch standup", start: ListFixture.date(hour: 10, minute: 15), status: .recording),
                ListFixture.meeting(4, "Yesterday", start: ListFixture.date(day: 10, hour: 15)),
            ],
            upcoming: [
                ListFixture.event("e2", "Planning", start: ListFixture.date(hour: 15)),
                ListFixture.event("e1", "Sync", start: ListFixture.date(hour: 13)),
                ListFixture.event("e3", "Tomorrow intro", start: ListFixture.date(day: 12, hour: 9)),
            ],
            now: ListFixture.now, calendar: ListFixture.calendar
        )
        #expect(overview.cards.map(\.id) == [.meeting(2), .meeting(1), .meeting(3), .event("e1"), .event("e2")])
        #expect(overview.cards.map(\.kind) == [.recorded(.processing), .recorded(.completed), .live, .upcoming, .upcoming])
        #expect(overview.cards.map(\.statusLabel) == ["Processing", "Notes ready", "Recording", "Coming up", "Coming up"])
        #expect(overview.countLine == "2 recorded · 1 live · 2 coming up")
        #expect(overview.nextLine == nil)
        #expect(overview.nowFraction > 0 && overview.nowFraction < 1)
        #expect(overview.spans.count == 5)
    }

    @Test("An empty day shows the quiet line and names the next event")
    func emptyDay() {
        let overview = TodayOverviewLogic.overview(
            meetings: [ListFixture.meeting(4, "Yesterday", start: ListFixture.date(day: 10, hour: 15))],
            upcoming: [ListFixture.event("e3", "Partner intro", start: ListFixture.date(day: 12, hour: 9))],
            now: ListFixture.now, calendar: ListFixture.calendar
        )
        #expect(overview.isEmpty)
        #expect(overview.emptyLine == "Nothing today yet")
        #expect(overview.countLine == "No meetings")
        #expect(overview.nextLine?.hasPrefix("Next: Partner intro, tomorrow ") == true)

        let nothing = TodayOverviewLogic.overview(meetings: [], upcoming: [], now: ListFixture.now, calendar: ListFixture.calendar)
        #expect(nothing.isEmpty && nothing.nextLine == nil)
    }

    @Test("The day ends at local midnight")
    func localMidnightBoundary() {
        let lateNight = ListFixture.date(hour: 23, minute: 59)
        let afterMidnight = ListFixture.date(day: 12, hour: 0, minute: 1)
        let meetings = [ListFixture.meeting(1, "Late call", start: ListFixture.date(hour: 23, minute: 30), minutes: 20)]
        let events = [ListFixture.event("e1", "Early call", start: ListFixture.date(day: 12, hour: 0, minute: 30))]

        let before = TodayOverviewLogic.overview(meetings: meetings, upcoming: events, now: lateNight, calendar: ListFixture.calendar)
        #expect(before.cards.map(\.id) == [.meeting(1)])
        #expect(before.nextLine?.contains("Early call") == true)

        let after = TodayOverviewLogic.overview(meetings: meetings, upcoming: events, now: afterMidnight, calendar: ListFixture.calendar)
        #expect(after.cards.map(\.id) == [.event("e1")])
        #expect(after.day == ListFixture.calendar.startOfDay(for: afterMidnight))
    }

    @Test("A recording that crossed midnight stays live; a stale one does not")
    func liveAcrossMidnight() {
        let afterMidnight = ListFixture.date(day: 12, hour: 0, minute: 10)
        let overview = TodayOverviewLogic.overview(
            meetings: [
                ListFixture.meeting(1, "Late call", start: ListFixture.date(hour: 23, minute: 50), status: .recording),
                ListFixture.meeting(2, "Stale", start: ListFixture.date(day: 9, hour: 9), status: .recording),
            ],
            upcoming: [], now: afterMidnight, calendar: ListFixture.calendar
        )
        #expect(overview.cards.map(\.id) == [.meeting(1)])
        #expect(overview.liveCount == 1)
    }

    @Test("Ended events, all-day events and events already recorded are left out")
    func upcomingFilters() {
        var allDay = ListFixture.event("e4", "Offsite", start: ListFixture.date(hour: 0), minutes: 1_440)
        allDay = UnifiedCalendarEvent(id: allDay.id, title: allDay.title, startDate: allDay.startDate,
                                      endDate: allDay.endDate, isAllDay: true, source: .eventKit)
        let overview = TodayOverviewLogic.overview(
            meetings: [ListFixture.meeting(1, "Sync", start: ListFixture.date(hour: 10), calendarEventID: "e2")],
            upcoming: [
                ListFixture.event("e1", "Over", start: ListFixture.date(hour: 9)),
                ListFixture.event("e2", "Sync", start: ListFixture.date(hour: 10)),
                ListFixture.event("e3", "In progress", start: ListFixture.date(hour: 10, minute: 15)),
                allDay,
            ],
            now: ListFixture.now, calendar: ListFixture.calendar
        )
        #expect(overview.cards.map(\.id) == [.meeting(1), .event("e3")])
        #expect(overview.countLine == "1 recorded · 1 coming up")
    }

    @Test("Many meetings keep their order and every one gets a span inside the day line")
    func manyMeetings() {
        let meetings = (0..<14).map { index in
            ListFixture.meeting(Int64(index + 1), "Meeting \(index)",
                                start: ListFixture.date(hour: 0, minute: 30).addingTimeInterval(Double(index) * 2_400), minutes: 25)
        }
        let overview = TodayOverviewLogic.overview(meetings: meetings, upcoming: [],
                                                   now: ListFixture.date(hour: 23), calendar: ListFixture.calendar)
        #expect(overview.cards.count == 14)
        #expect(overview.cards.map(\.start) == overview.cards.map(\.start).sorted())
        #expect(overview.spans.allSatisfy { $0.start >= 0 && $0.end <= 1 && $0.start <= $0.end })
    }

    @Test("Durations read in minutes and hours, and a note has none")
    func durations() {
        #expect(MeetingsListFormatting.duration(25 * 60) == "25 min")
        #expect(MeetingsListFormatting.duration(65 * 60) == "1 h 5 min")
        #expect(MeetingsListFormatting.duration(120 * 60) == "2 h")
        #expect(MeetingsListFormatting.duration(0) == nil)
        #expect(MeetingsListFormatting.shortDuration(25 * 60) == "25m")
        #expect(MeetingsListFormatting.shortDuration(65 * 60) == "1h 5m")
        #expect(MeetingsListFormatting.shortDuration(120 * 60) == "2h")
        #expect(MeetingsListFormatting.shortDuration(0) == nil)
    }

    @Test("The Today band fits as many cards a row as stay readable, so a normal day is one row")
    func bandColumns() {
        #expect(TodayOverviewBand.columns(forWidth: 985) == 6)
        #expect(TodayOverviewBand.columns(forWidth: 3000) == TodayOverviewBand.maximumColumns)
        #expect(TodayOverviewBand.columns(forWidth: 600) == 4)
        #expect(TodayOverviewBand.columns(forWidth: 200) == 1)
    }
}

// MARK: - 6. BOTTOM EDGE
@Suite("Meetings bottom edge")
struct MeetingsBottomEdgeTests {
    private func layout(
        _ tab: DashboardTab,
        _ navigation: MeetingsNavigationState = .browser,
        search: Bool = false,
        people: Bool = false,
        open: Bool = false
    ) -> (composer: MeetingsBottomEdge.Composer, showsActionBar: Bool) {
        MeetingsBottomEdge.layout(tab: tab, navigation: navigation, searchActive: search,
                                  showsPeople: people, chatPanelOpen: open)
    }

    @Test("The list screens give the bottom edge to the action bar; People and search results keep the docked composer")
    func bottomEdgeOwner() {
        #expect(layout(.meetings) == (.collapsed, true))
        #expect(layout(.meetings, .document(1)) == (.docked, false))
        #expect(layout(.meetings, search: true) == (.docked, false))
        #expect(layout(.meetings, people: true) == (.docked, false))
        #expect(layout(.timeline) == (.collapsed, true))
        #expect(layout(.dictations) == (.collapsed, true))
        #expect(layout(.dictations, open: true) == (.panel, true))
        #expect(layout(.timeline, search: true) == (.docked, false))
        #expect(layout(.settings) == (.none, false))
    }

    @Test("Command-J opens the composer over the action bar, and the composer stays mounted while folded")
    @MainActor
    func composerStaysReachable() {
        #expect(layout(.meetings, open: true) == (.panel, true))
        // Folded, not removed: the native editor, its selection and its undo history survive.
        #expect(layout(.meetings).composer != .none)
        let chrome = MeetingsListChrome()
        let focus = chrome.chatFocusRequest
        chrome.toggleChatPanel()
        #expect(chrome.chatPanelOpen && chrome.chatFocusRequest == focus + 1)
        chrome.toggleChatPanel()
        #expect(!chrome.chatPanelOpen && chrome.chatFocusRequest == focus + 1)
        #expect(MeetingsBottomEdge.listShortcuts.contains(MeetingsBottomEdge.askShortcut))
    }

    @Test("Rows carry status, folder, start time and length as accessories")
    func rowAccessories() {
        let utc = TimeZone(identifier: "UTC")!
        let start = Date(timeIntervalSince1970: 1_765_447_200)
        let recording = ListFixture.meeting(1, "Standup", start: start, minutes: 25, status: .recording)
        let accessories = MeetingsListLogic.accessories(for: recording, folderName: "Clients",
                                                        locale: Locale(identifier: "en_GB"), timeZone: utc)
        #expect(accessories == [.tag("Recording", .destructive), .folder("Clients"), .text("10:00"), .text("25m")])
        let processing = ListFixture.meeting(2, "Budget", start: start, minutes: 0, status: .processing)
        #expect(MeetingsListLogic.accessories(for: processing, folderName: nil, locale: Locale(identifier: "en_GB"), timeZone: utc)
                == [.tag("Processing", .warning), .text("10:00")])
    }
}
