// ───────────────────────────────────────────────────────────────
// MODULE: Meetings List Layout
// ───────────────────────────────────────────────────────────────
// The keyboard list of the Meetings screen: which items the selection walks, which bottom edge
// the screen shows, and the detail pane that follows the selection in a wide window.
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. ITEMS
/// One stop of the Meetings list selection. A meeting of today appears twice, as its Today card
/// and as its list row, and the two are separate stops.
enum MeetingsListItemID: Hashable {
    case today(TodayCardID)
    case meeting(Int64)

    var meetingID: Int64? {
        switch self {
        case .meeting(let id), .today(.meeting(let id)): return id
        case .today(.event): return nil
        }
    }

    var eventID: String? {
        if case .today(.event(let id)) = self { return id }
        return nil
    }
}

enum MeetingsListLogic {
    /// The order the arrow keys walk: the Today band first, then every row in display order.
    static func order(today: TodayOverview?, groups: [MeetingDayGroup]) -> [MeetingsListItemID] {
        let cards = today?.cards.map { MeetingsListItemID.today($0.id) } ?? []
        return cards + groups.flatMap { $0.meetings.map { MeetingsListItemID.meeting($0.id) } }
    }

    /// The selection the screen draws: the stored one while it is still listed, else the first
    /// meeting row, as Raycast selects the first row of its list; the first Today card only when
    /// there is no row.
    static func effectiveSelection(_ stored: MeetingsListItemID?, order: [MeetingsListItemID]) -> MeetingsListItemID? {
        if let stored, order.contains(stored) { return stored }
        return order.first { if case .meeting = $0 { return true }; return false } ?? order.first
    }

    /// Where Command-T jumps: the first card of the Today band, or nil when the band is not shown.
    static func firstTodayItem(in order: [MeetingsListItemID]) -> MeetingsListItemID? {
        order.first { if case .today = $0 { return true }; return false }
    }

    /// The detail pane needs room beside a readable list, so a narrow window hides it.
    static let detailPaneMinimumWidth: CGFloat = 820
    static let detailPaneWidth: CGFloat = 330

    static func showsDetailPane(width: CGFloat) -> Bool {
        width >= rem(detailPaneMinimumWidth)
    }

    /// The accessories of one row, left to right: a live or working state, the device a synced
    /// meeting came from, the folder when it is not the one being browsed, the start time and the length.
    static func accessories(
        for meeting: MeetingRecord,
        folderName: String?,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> [MuesliListAccessory] {
        var accessories: [MuesliListAccessory] = []
        switch meeting.status {
        case .recording: accessories.append(.tag("Recording", .destructive))
        case .processing: accessories.append(.tag("Processing", .warning))
        case .failed: accessories.append(.tag("Failed", .destructive))
        case .completed, .noteOnly: break
        }
        if let origin = SyncOriginDisplay.badgeLabel(forMeetingSource: meeting.source) {
            accessories.append(.tag(origin, .accent))
        }
        if let folderName { accessories.append(.folder(folderName)) }
        if hasSavedRecording(meeting) {
            accessories.append(.symbol("speaker.wave.2", label: "Saved recording"))
        }
        if let start = MeetingBrowserLogic.parseDate(meeting.startTime) {
            var style = Date.FormatStyle(date: .omitted, time: .shortened)
            style.locale = locale
            style.timeZone = timeZone
            accessories.append(.text(start.formatted(style)))
        }
        if meeting.source != .granolaImport, let duration = MeetingsListFormatting.shortDuration(meeting.durationSeconds) {
            accessories.append(.text(duration))
        }
        return accessories
    }

    /// A meeting whose audio is kept on disk, which the meeting page can play.
    static func hasSavedRecording(_ meeting: MeetingRecord) -> Bool {
        guard let path = meeting.savedRecordingPath else { return false }
        return !path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Where the Today band shows. The whole library shows the day with its calendar events;
    /// a folder shows its own meetings of today when it has any, since events belong to no
    /// folder; a search narrows the list to matches, so the band steps aside.
    static func todayBandScope(selectedFolderID: Int64?, query: String) -> TodayBandScope {
        guard query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return .hidden }
        return selectedFolderID == nil ? .library : .folder
    }

    static func icon(for meeting: MeetingRecord) -> MuesliListIcon {
        switch meeting.status {
        case .recording: return .symbol("record.circle")
        case .processing: return .symbol("hourglass")
        case .noteOnly: return .symbol("note.text")
        case .failed: return .symbol("exclamationmark.triangle")
        case .completed: return .symbol(meeting.source == .audioImport ? "square.and.arrow.down" : "waveform")
        }
    }

    /// "Grandparent / Parent / Folder" for a meeting outside the browsed folder, else nil.
    static func folderPath(of meeting: MeetingRecord, folders: [MeetingFolder], browsedFolderID: Int64?) -> String? {
        guard let folderID = meeting.folderID, folderID != browsedFolderID else { return nil }
        return folderPath(folderID, folders: folders)
    }

    static func folderPath(_ folderID: Int64, folders: [MeetingFolder]) -> String? {
        let byID = Dictionary(folders.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        guard let folder = byID[folderID] else { return nil }
        var parts = [folder.name]
        var current = folder.parentID
        var seen: Set<Int64> = [folder.id]
        while let parentID = current, let parent = byID[parentID], seen.insert(parentID).inserted {
            parts.insert(parent.name, at: 0)
            current = parent.parentID
        }
        return parts.joined(separator: " / ")
    }
}

/// Where the Today band of the Meetings list shows, and which meetings and events it covers.
enum TodayBandScope: Equatable {
    case library
    case folder
    case hidden

    /// The calendar events the band offers: the whole library only.
    func events(_ upcoming: [UnifiedCalendarEvent]) -> [UnifiedCalendarEvent] {
        self == .library ? upcoming : []
    }

    /// The library always shows the band, with its quiet line on an empty day; a folder only
    /// when it has a meeting today.
    func shows(_ overview: TodayOverview) -> Bool {
        switch self {
        case .library: return true
        case .folder: return !overview.isEmpty
        case .hidden: return false
        }
    }
}

// MARK: - 3. BOTTOM EDGE
/// Which control owns the bottom edge. On the Meetings list, the Timeline, Dictations and a meeting
/// page the action bar takes it and the chat composer floats over it as a panel with Command-J; the
/// People directory and search results keep the docked composer. The composer stays mounted, folded, so its native editor,
/// draft, selection and undo history follow the person between screens and survive the panel
/// closing.
enum MeetingsBottomEdge {
    enum Composer: Equatable {
        /// Not part of this screen.
        case none
        /// Docked along the bottom edge, as on every browsing screen.
        case docked
        /// Mounted but folded away under the action bar.
        case collapsed
        /// Opened by Command-J as a floating panel anchored to the action bar.
        case panel

        /// Only the docked composer takes room from the page; the panel floats over it.
        var takesPageSpace: Bool { self == .docked }
        var floats: Bool { self == .panel }
    }

    /// The widest the floating composer panel grows, so it reads as a panel beside the page.
    static let panelWidth: CGFloat = 560

    static let askShortcut = MuesliShortcut("j", .command)
    static let actionsShortcut = MuesliShortcut("k", .command)
    static let newMeetingShortcut = MuesliShortcut("n", .command)
    static let renameShortcut = MuesliShortcut("r", .command)
    static let moveShortcut = MuesliShortcut("m", [.command, .shift])
    static let deleteShortcut = MuesliShortcut("x", .control)
    /// Stop belongs to the Meeting menu; the list shows its key and leaves it to the menu.
    static let stopShortcut = MuesliShortcut(".", .command)
    /// Selects the first card of the Today band.
    static let todayShortcut = MuesliShortcut("t", .command)

    /// Every key the Meetings list answers itself. None may belong to a menu item.
    static let listShortcuts: [MuesliShortcut] = [
        askShortcut, actionsShortcut, newMeetingShortcut, renameShortcut, moveShortcut, deleteShortcut, todayShortcut,
    ]

    /// `documentOpen` is true while the window shows a meeting page, from the Meetings list,
    /// the Timeline or a search.
    static func layout(
        tab: DashboardTab,
        navigation: MeetingsNavigationState,
        searchActive: Bool,
        showsPeople: Bool,
        chatPanelOpen: Bool,
        documentOpen: Bool = false
    ) -> (composer: Composer, showsActionBar: Bool) {
        if documentOpen { return (chatPanelOpen ? .panel : .collapsed, true) }
        guard [.timeline, .dictations, .meetings].contains(tab) else { return (.none, false) }
        guard !searchActive else { return (.docked, false) }
        if tab == .meetings, navigation != .browser || showsPeople { return (.docked, false) }
        return (chatPanelOpen ? .panel : .collapsed, true)
    }
}

/// What the action bar shows, published by the list screen or the open meeting page for the
/// dashboard that draws the bar under the composer.
struct MeetingsActionBarContent: Equatable {
    var title: String
    var detail: String?
    var toast: String?
    /// A second action the bar names before the primary one, such as Move with its shortcut.
    var secondaryLabel: String? = nil
    var secondaryShortcut: MuesliShortcut? = nil
    var primaryLabel: String?
}

/// The state the Meetings list and the meeting page share with the dashboard: the bottom edge
/// belongs to the dashboard, which keeps the one chat composer, while the screen knows its
/// selection and actions. Only one of the two screens shows at a time.
@MainActor
@Observable
final class MeetingsListChrome {
    var showsPeople = false
    var chatPanelOpen = false
    var bar: MeetingsActionBarContent?
    /// Bumped by the bar; the list answers with the selected item's primary action.
    var primaryRequest = 0
    /// Bumped by the bar; the list opens or closes its action panel.
    var actionsRequest = 0
    /// Bumped by the bar; the screen runs the second action the bar names.
    var secondaryRequest = 0
    /// Bumped when the composer opens, so it takes the caret.
    var chatFocusRequest = 0

    func toggleChatPanel() {
        chatPanelOpen.toggle()
        if chatPanelOpen { chatFocusRequest &+= 1 }
    }

    /// Folds the composer away again; its draft stays in the one mounted composer.
    func closeChatPanel() {
        chatPanelOpen = false
    }
}

// MARK: - 4. OPEN PANEL
/// A panel the Meetings list or a meeting page opens as it appears. The app always starts with
/// none; the screenshot reference sets one to draw the action panel and the chat panel.
enum MeetingsListOpenPanel {
    case none, actions, chat
}

private struct MeetingsListOpenPanelKey: EnvironmentKey {
    static let defaultValue = MeetingsListOpenPanel.none
}

extension EnvironmentValues {
    var meetingsListOpenPanel: MeetingsListOpenPanel {
        get { self[MeetingsListOpenPanelKey.self] }
        set { self[MeetingsListOpenPanelKey.self] = newValue }
    }
}

// MARK: - 5. DETAIL PANE
/// The pane on the right of a wide Meetings list. It follows the selection: a meeting shows its
/// title, status, date, people, folder and template, then its summary; a calendar event its time,
/// guests and link.
struct MeetingsDetailPane: View {
    let meeting: MeetingRecord?
    let event: UnifiedCalendarEvent?
    let folders: [MeetingFolder]
    let controller: MuesliController
    @State private var people: [String] = []

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let meeting {
                    meetingDetail(meeting)
                } else if let event {
                    eventDetail(event)
                } else {
                    Text("Nothing selected")
                        .font(MuesliTheme.callout())
                        .foregroundStyle(MuesliTheme.textTertiary)
                }
            }
            .padding(.horizontal, rem(18))
            .padding(.vertical, rem(16))
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(MuesliTheme.backgroundBase)
        .task(id: meeting?.id) {
            people = []
            guard let id = meeting?.id else { return }
            let found = (try? await controller.meetingParticipants(meetingID: id)) ?? []
            guard !Task.isCancelled else { return }
            people = found.map(\.displayName)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Details")
    }

    @ViewBuilder
    private func meetingDetail(_ meeting: MeetingRecord) -> some View {
        heading(meeting.title, status: meeting.status.displayLabel)
        keyGrid {
            field("Date", Self.dateLine(meeting))
            field("People", people.isEmpty ? "None added" : people.joined(separator: ", "))
            field("Folder", meeting.folderID.flatMap { MeetingsListLogic.folderPath($0, folders: folders) } ?? "None")
            if let template = meeting.selectedTemplateName, !template.isEmpty {
                field("Template", template)
            }
        }
        let summary = Self.summary(meeting)
        Text(Self.summaryTitle(meeting))
            .font(MuesliTheme.font(size: 13, weight: .medium))
            .foregroundStyle(MuesliTheme.textPrimary)
            .padding(.bottom, rem(4))
        Text(summary.isEmpty ? "No notes yet." : summary)
            .font(MuesliTheme.callout())
            .foregroundStyle(summary.isEmpty ? MuesliTheme.textTertiary : MuesliTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }

    @ViewBuilder
    private func eventDetail(_ event: UnifiedCalendarEvent) -> some View {
        heading(event.title, status: "Coming up")
        keyGrid {
            field("Time", "\(event.startDate.formatted(date: .abbreviated, time: .shortened)) to \(event.endDate.formatted(date: .omitted, time: .shortened))")
            field("People", event.attendees.isEmpty ? "None listed" : event.attendees.map(\.displayName).joined(separator: ", "))
            if let host = event.meetingURL?.host() {
                field("Link", host)
            }
        }
    }

    private func heading(_ title: String, status: String) -> some View {
        VStack(alignment: .leading, spacing: rem(4)) {
            Text(title)
                .font(MuesliTheme.font(size: 15, weight: .semibold))
                .foregroundStyle(MuesliTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(status)
                .font(MuesliTheme.callout())
                .foregroundStyle(MuesliTheme.textSecondary)
        }
    }

    /// The facts between two hairlines, as Raycast's metadata list draws them.
    private func keyGrid<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: rem(6)) {
            content()
        }
        .padding(.vertical, rem(12))
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(MuesliTheme.listHairline).frame(height: 1) }
        .overlay(alignment: .bottom) { Rectangle().fill(MuesliTheme.listHairline).frame(height: 1) }
        .padding(.vertical, rem(12))
    }

    private func field(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: rem(10)) {
            Text(label)
                .font(MuesliTheme.font(size: 12))
                .foregroundStyle(MuesliTheme.textTertiary)
                .frame(width: rem(80), alignment: .leading)
            Text(value)
                .font(MuesliTheme.font(size: 12))
                .foregroundStyle(MuesliTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    /// What the text under the facts is: the notes, the agenda typed before the meeting, or the transcript.
    static func summaryTitle(_ meeting: MeetingRecord) -> String {
        if !meeting.formattedNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Notes" }
        if !meeting.manualNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Agenda" }
        return "Transcript"
    }

    private static func dateLine(_ meeting: MeetingRecord) -> String {
        guard let start = MeetingBrowserLogic.parseDate(meeting.startTime) else {
            return MeetingBrowserLogic.formatStartTime(meeting.startTime)
        }
        let date = start.formatted(date: .abbreviated, time: .shortened)
        guard let duration = MeetingsListFormatting.duration(meeting.durationSeconds) else { return date }
        return "\(date), \(duration)"
    }

    /// The notes as written, or the agenda typed before the meeting, trimmed to a readable length.
    static func summary(_ meeting: MeetingRecord) -> String {
        let source: String
        if !meeting.formattedNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            source = meeting.formattedNotes
        } else if !meeting.manualNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            source = meeting.manualNotes
        } else {
            source = meeting.rawTranscript
        }
        let trimmed = source.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count > 1_200 ? String(trimmed.prefix(1_200)) + "…" : trimmed
    }
}
