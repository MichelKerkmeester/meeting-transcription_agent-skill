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

    /// The selection the screen draws: the stored one while it is still listed, else the first item.
    static func effectiveSelection(_ stored: MeetingsListItemID?, order: [MeetingsListItemID]) -> MeetingsListItemID? {
        if let stored, order.contains(stored) { return stored }
        return order.first
    }

    /// The detail pane needs room beside a readable list, so a narrow window hides it.
    static let detailPaneMinimumWidth: CGFloat = 820
    static let detailPaneWidth: CGFloat = 320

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
        if let start = MeetingBrowserLogic.parseDate(meeting.startTime) {
            var style = Date.FormatStyle(date: .omitted, time: .shortened)
            style.locale = locale
            style.timeZone = timeZone
            accessories.append(.text(start.formatted(style)))
        }
        if meeting.source != .granolaImport, let duration = MeetingsListFormatting.duration(meeting.durationSeconds) {
            accessories.append(.text(duration))
        }
        return accessories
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

// MARK: - 3. BOTTOM EDGE
/// Which control owns the bottom edge. On the Meetings list the action bar takes it and the chat
/// composer opens over it with Command-J; every other browsing screen keeps the docked composer.
/// The composer stays mounted on the list, collapsed, so its native editor, selection and undo
/// history follow the person between screens.
enum MeetingsBottomEdge {
    enum Composer: Equatable {
        /// Not part of this screen.
        case none
        /// Docked along the bottom edge, as on every browsing screen.
        case docked
        /// Mounted but folded away under the action bar.
        case collapsed
        /// Opened over the action bar by Command-J.
        case panel
    }

    static let askShortcut = MuesliShortcut("j", .command)
    static let actionsShortcut = MuesliShortcut("k", .command)
    static let newMeetingShortcut = MuesliShortcut("n", .command)
    static let renameShortcut = MuesliShortcut("r", .command)
    static let moveShortcut = MuesliShortcut("m", [.command, .shift])
    static let deleteShortcut = MuesliShortcut("x", .control)
    /// Stop belongs to the Meeting menu; the list shows its key and leaves it to the menu.
    static let stopShortcut = MuesliShortcut(".", .command)

    /// Every key the Meetings list answers itself. None may belong to a menu item.
    static let listShortcuts: [MuesliShortcut] = [
        askShortcut, actionsShortcut, newMeetingShortcut, renameShortcut, moveShortcut, deleteShortcut,
    ]

    static func layout(
        tab: DashboardTab,
        navigation: MeetingsNavigationState,
        searchActive: Bool,
        showsPeople: Bool,
        chatPanelOpen: Bool
    ) -> (composer: Composer, showsActionBar: Bool) {
        guard [.timeline, .dictations, .meetings].contains(tab) else { return (.none, false) }
        guard tab == .meetings, navigation == .browser, !searchActive, !showsPeople else { return (.docked, false) }
        return (chatPanelOpen ? .panel : .collapsed, true)
    }
}

/// What the action bar of the Meetings list shows, published by the list for the dashboard
/// that draws the bar under the composer.
struct MeetingsActionBarContent: Equatable {
    var title: String
    var detail: String?
    var toast: String?
    var primaryLabel: String?
}

/// The state the Meetings list shares with the dashboard: the bottom edge belongs to the
/// dashboard, which keeps the one chat composer, while the list knows the selection.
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
    /// Bumped when the composer opens, so it takes the caret.
    var chatFocusRequest = 0

    func toggleChatPanel() {
        chatPanelOpen.toggle()
        if chatPanelOpen { chatFocusRequest &+= 1 }
    }
}

// MARK: - 4. OPEN PANEL
/// A panel the Meetings list opens as it appears. The app always starts with none; the
/// screenshot reference sets one to draw the action panel and the chat panel.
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
            VStack(alignment: .leading, spacing: rem(14)) {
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
            .padding(rem(16))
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
        Text(meeting.title)
            .font(MuesliTheme.title3())
            .foregroundStyle(MuesliTheme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: rem(8)) {
            field("Status", meeting.status.displayLabel)
            field("Date", Self.dateLine(meeting))
            field("People", people.isEmpty ? "None added" : people.joined(separator: ", "))
            field("Folder", meeting.folderID.flatMap { MeetingsListLogic.folderPath($0, folders: folders) } ?? "Unfiled")
            if let template = meeting.selectedTemplateName, !template.isEmpty {
                field("Template", template)
            }
        }
        Rectangle().fill(MuesliTheme.surfaceBorder).frame(height: 1)
        let summary = Self.summary(meeting)
        Text(summary.isEmpty ? "No notes yet." : summary)
            .font(MuesliTheme.callout())
            .foregroundStyle(summary.isEmpty ? MuesliTheme.textTertiary : MuesliTheme.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
    }

    @ViewBuilder
    private func eventDetail(_ event: UnifiedCalendarEvent) -> some View {
        Text(event.title)
            .font(MuesliTheme.title3())
            .foregroundStyle(MuesliTheme.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
        VStack(alignment: .leading, spacing: rem(8)) {
            field("Status", "Coming up")
            field("Time", "\(event.startDate.formatted(date: .abbreviated, time: .shortened)) to \(event.endDate.formatted(date: .omitted, time: .shortened))")
            field("People", event.attendees.isEmpty ? "None listed" : event.attendees.map(\.displayName).joined(separator: ", "))
            if let host = event.meetingURL?.host() {
                field("Link", host)
            }
        }
    }

    private func field(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: rem(8)) {
            Text(label)
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.textTertiary)
                .frame(width: rem(64), alignment: .leading)
            Text(value)
                .font(MuesliTheme.callout())
                .foregroundStyle(MuesliTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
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
