// ───────────────────────────────────────────────────────────────
// MODULE: Activity List Layout
// ───────────────────────────────────────────────────────────────
// The keyboard list of the Timeline and Dictations screens: their shortcuts, what one row shows,
// what Return does on it, which actions the panel lists, the gray stats line and which notice the
// action bar carries.
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI
import MuesliCore

// MARK: - 2. SHORTCUTS
enum ActivityShortcuts {
    /// Return copies a row's text, or opens a meeting or a Vidshot.
    static let primary = MuesliShortcut.returnKey
    static let paste = MuesliShortcut(key: .returnKey, .command)
    static let details = MuesliShortcut("y", .command)
    static let delete = MeetingsBottomEdge.deleteShortcut
    static let ask = MeetingsBottomEdge.askShortcut
    static let actions = MeetingsBottomEdge.actionsShortcut

    /// Every key the two screens answer themselves. None may belong to a menu item.
    static let listShortcuts: [MuesliShortcut] = [ask, actions, paste, details, delete]
}

// MARK: - 3. ROWS
enum ActivityKind: Equatable {
    case dictation, meeting, cotypist, quill, vidshot
}

/// What Return does on a row: text is copied, a meeting or a Vidshot opens.
enum ActivityPrimary: Equatable {
    case copy(String)
    case open(String)

    var label: String {
        switch self {
        case .copy(let label), .open(let label): return label
        }
    }
}

/// One line of the Timeline or Dictations list, as the list draws it and the keyboard drives it.
struct ActivityRow: Equatable {
    let id: String
    let kind: ActivityKind
    let time: String
    let title: String
    /// Nil on the Dictations list, where every row is a dictation and the time column leads.
    let icon: MuesliListIcon?
    let accessories: [MuesliListAccessory]
    let primary: ActivityPrimary
    /// The text Return copies and Command-Return pastes; nil for a row that opens.
    let text: String?
    /// Whether Command-Y shows more below the row: the whole text, a computer-use trace or a
    /// Quill conversation. A title is cut to the window width, so any text may need it.
    let hasDetails: Bool
}

struct ActivityDayGroup: Identifiable {
    let id: Date
    let header: String
    let entries: [TimelineEntry]
}

enum ActivityListLogic {
    /// The start time as the left accessory, in the locale's short time.
    static func time(_ raw: String, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        guard let date = MeetingBrowserLogic.parseDate(raw) else { return MeetingBrowserLogic.formatStartTime(raw) }
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.locale = locale
        style.timeZone = timeZone
        return date.formatted(style)
    }

    /// A text as one line: line breaks and runs of spaces become one space.
    static func title(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// `showsKind` is true on the Timeline, where rows of every kind mix; the Dictations list
    /// names only the dictations that are not plain ones.
    static func row(
        for entry: TimelineEntry,
        showsKind: Bool = true,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> ActivityRow {
        let time = time(entry.timestamp, locale: locale, timeZone: timeZone)
        switch entry {
        case .dictation(let record):
            return dictationRow(record, id: entry.id, time: time, showsKind: showsKind)
        case .meeting(let record):
            var accessories: [MuesliListAccessory] = []
            switch record.status {
            case .recording: accessories.append(.tag("Recording", .destructive))
            case .processing: accessories.append(.tag("Processing", .warning))
            case .failed: accessories.append(.tag("Failed", .destructive))
            case .completed, .noteOnly: break
            }
            if let origin = SyncOriginDisplay.badgeLabel(forMeetingSource: record.source) {
                accessories.append(.tag(origin, .accent))
            }
            if record.source != .granolaImport, let duration = MeetingsListFormatting.shortDuration(record.durationSeconds) {
                accessories.append(.text(duration))
            }
            accessories.append(.tag("Meeting", .neutral))
            return ActivityRow(id: entry.id, kind: .meeting, time: time, title: record.title,
                               icon: .symbol("person.2"), accessories: accessories,
                               primary: .open("Open meeting"), text: nil, hasDetails: false)
        case .cotypist(let record):
            let text = record.acceptances.map { $0.contextBefore + $0.text }.joined(separator: "\n")
            var accessories: [MuesliListAccessory] = []
            if !record.targetAppName.isEmpty { accessories.append(.text(record.targetAppName)) }
            accessories.append(.tag("Cotypist", .neutral))
            return ActivityRow(id: entry.id, kind: .cotypist, time: time,
                               title: title(record.acceptances.last.map { $0.contextBefore + $0.text } ?? "Cotypist"),
                               icon: .symbol("text.cursor"), accessories: accessories,
                               primary: .copy("Copy sentences"), text: text, hasDetails: true)
        case .quill(let record):
            let turns = "\(record.turnCount) \(record.turnCount == 1 ? "turn" : "turns")"
            return ActivityRow(id: entry.id, kind: .quill, time: time,
                               title: title(record.turns.first?.question ?? "Quill conversation"),
                               icon: .symbol("quote.bubble"), accessories: [.text(turns), .tag("Quill", .neutral)],
                               primary: .copy("Copy answer"), text: record.turns.last?.answer,
                               hasDetails: true)
        case .vidshot(let record):
            let seconds = Int(max(0, record.durationMs / 1000))
            return ActivityRow(id: entry.id, kind: .vidshot, time: time, title: "Vidshot",
                               icon: .symbol("video"),
                               accessories: [.text(String(format: "%d:%02d", seconds / 60, seconds % 60)), .tag("Vidshot", .neutral)],
                               primary: .open("Open Vidshot"), text: nil, hasDetails: false)
        }
    }

    private static func dictationRow(_ record: DictationRecord, id: String, time: String, showsKind: Bool) -> ActivityRow {
        var accessories: [MuesliListAccessory] = []
        if let trace = record.computerUseTrace, record.source != "quil" {
            accessories.append(.text(DictationDetailLogic.displayFinalStatus(trace.finalStatus)))
        }
        if let app = record.targetAppName, !app.isEmpty { accessories.append(.tag(app, .neutral)) }
        if let origin = SyncOriginDisplay.badgeLabel(forDictationSource: record.source) {
            accessories.append(.tag(origin, .accent))
        }
        let kind = dictationKind(record.source)
        if showsKind || kind != "Dictation" { accessories.append(.tag(kind, .neutral)) }
        return ActivityRow(id: id, kind: .dictation, time: time, title: title(record.rawText),
                           icon: showsKind ? .symbol(record.source == "cua" ? "cursorarrow.click" : "mic") : nil,
                           accessories: accessories, primary: .copy("Copy"), text: record.rawText, hasDetails: true)
    }

    /// The kind a dictation's source names: a computer-use command, a Quill rewrite, a voice
    /// note or a plain dictation.
    static func dictationKind(_ source: String) -> String {
        switch source {
        case "cua": return "CUA"
        case "quil": return "Quill"
        case "voice_note": return "Voice note"
        default: return "Dictation"
        }
    }

    /// Entries by local day, newest day first and newest entry first within a day.
    static func dayGroups(_ entries: [TimelineEntry], now: Date = Date(), calendar: Calendar = .current) -> [ActivityDayGroup] {
        let today = calendar.startOfDay(for: now)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
        var byDay: [Date: [TimelineEntry]] = [:]
        for entry in entries {
            let date = MeetingBrowserLogic.parseDate(entry.timestamp) ?? .distantPast
            byDay[calendar.startOfDay(for: date), default: []].append(entry)
        }
        return byDay.keys.sorted(by: >).map { day in
            let header: String
            if day == today {
                header = "Today"
            } else if day == yesterday {
                header = "Yesterday"
            } else {
                header = day.formatted(.dateTime.weekday(.wide).day().month(.wide))
            }
            let sorted = (byDay[day] ?? []).sorted {
                (MeetingBrowserLogic.parseDate($0.timestamp) ?? .distantPast) > (MeetingBrowserLogic.parseDate($1.timestamp) ?? .distantPast)
            }
            return ActivityDayGroup(id: day, header: header, entries: sorted)
        }
    }

    /// The selection the screen draws: the stored one while it is still listed, else the first row.
    static func effectiveSelection(_ stored: String?, order: [String]) -> String? {
        if let stored, order.contains(stored) { return stored }
        return order.first
    }
}

// MARK: - 4. ACTIONS
/// One command of a row as the action panel lists it, without what it does.
struct ActivityActionItem: Equatable {
    enum ID: String, Equatable {
        case open, copy, paste, details, copyTrace, delete
    }

    let id: ID
    let title: String
    let symbol: String
    var shortcut: MuesliShortcut? = nil
    var isDestructive = false
    var isEnabled = true
}

enum ActivityActionLogic {
    /// The actions of one row, Return's first and the destructive one last. A meeting has no
    /// delete here: it is deleted from its own page, as before.
    static func items(for row: ActivityRow, entry: TimelineEntry, isExpanded: Bool = false) -> [ActivityActionItem] {
        var items: [ActivityActionItem] = []
        switch row.primary {
        case .open(let label):
            items.append(ActivityActionItem(id: .open, title: label, symbol: "arrow.up.right.square",
                                            shortcut: ActivityShortcuts.primary))
        case .copy(let label):
            items.append(ActivityActionItem(id: .copy, title: label, symbol: "doc.on.doc", shortcut: ActivityShortcuts.primary,
                                            isEnabled: !(row.text ?? "").isEmpty))
            items.append(ActivityActionItem(id: .paste, title: "Paste to front app", symbol: "arrow.down.doc",
                                            shortcut: ActivityShortcuts.paste, isEnabled: !(row.text ?? "").isEmpty))
        }
        if row.hasDetails {
            let noun = row.kind == .quill ? "conversation" : "details"
            items.append(ActivityActionItem(id: .details, title: isExpanded ? "Hide \(noun)" : "Show \(noun)",
                                            symbol: isExpanded ? "chevron.up" : "chevron.down",
                                            shortcut: ActivityShortcuts.details))
        }
        if case .vidshot(let record) = entry {
            let busy = record.state == .recording || record.state == .processing
            items.append(ActivityActionItem(id: .copy, title: "Copy summary and transcript", symbol: "doc.on.doc",
                                            isEnabled: !busy))
        }
        if case .dictation(let record) = entry, record.computerUseTrace != nil, record.source != "quil" {
            items.append(ActivityActionItem(id: .copyTrace, title: "Copy CUA Trace", symbol: "list.bullet.clipboard"))
        }
        if let delete = deleteItem(for: entry) {
            items.append(delete)
        }
        return items
    }

    private static func deleteItem(for entry: TimelineEntry) -> ActivityActionItem? {
        let title: String
        var enabled = true
        switch entry {
        case .meeting: return nil
        case .dictation: title = "Delete dictation…"
        case .cotypist: title = "Remove from timeline…"
        case .quill: title = "Delete Quill conversation…"
        case .vidshot(let record):
            title = "Delete Vidshot…"
            enabled = record.state != .recording && record.state != .processing
        }
        return ActivityActionItem(id: .delete, title: title, symbol: "trash", shortcut: ActivityShortcuts.delete,
                                  isDestructive: true, isEnabled: enabled)
    }

    /// What the confirmation of a delete asks and says.
    static func deleteConfirmation(for entry: TimelineEntry) -> (title: String, button: String, message: String) {
        switch entry {
        case .dictation:
            return ("Delete Dictation", "Delete", "Are you sure you want to delete this dictation? This cannot be undone.")
        case .cotypist:
            return ("Remove from Timeline", "Remove", "The accepted Cotypist suggestions of this run leave the timeline.")
        case .quill:
            return ("Delete Quill Conversation", "Delete", "Every question and answer of this conversation will be deleted.")
        case .vidshot:
            return ("Delete this Vidshot and all its files?", "Delete Vidshot",
                    "The video, narration, transcript, frames, and capture data will be deleted.")
        case .meeting:
            return ("Delete Meeting", "Delete", "")
        }
    }
}

// MARK: - 5. KEYS
enum ActivityKeyLogic {
    enum Outcome: Equatable {
        case moveUp, moveDown, runPrimary, closeChat, clearQuery, toggleChat, toggleActions
        case action(MuesliShortcut)
        case ignore
    }

    /// What a key does on the list while the action panel is closed. Escape closes the composer
    /// first, then clears the search; the list leaves it alone after that, as the Meetings list does.
    static func outcome(
        for command: MuesliListCommand,
        focus: MuesliKeyRouting.Focus,
        chatOpen: Bool,
        hasQuery: Bool,
        hasRows: Bool
    ) -> Outcome {
        switch command {
        case .moveUp: return hasRows ? .moveUp : .ignore
        case .moveDown: return hasRows ? .moveDown : .ignore
        case .activate: return hasRows ? .runPrimary : .ignore
        case .escape:
            if chatOpen { return .closeChat }
            return hasQuery ? .clearQuery : .ignore
        case .shortcut(let shortcut):
            if shortcut == ActivityShortcuts.ask { return .toggleChat }
            if focus == .multiLineEditor { return .ignore }
            if shortcut == ActivityShortcuts.actions { return .toggleActions }
            return .action(shortcut)
        }
    }
}

// MARK: - 6. STATS LINE
/// One gray figure of the header line, opening its Insights section when clicked.
struct ActivityStat: Equatable {
    /// The figure, drawn in the primary ink: "93".
    let value: String
    /// What it counts, in gray: "words dictated".
    let label: String
    let section: InsightsSection
    let help: String

    var text: String { "\(value) \(label)" }
}

enum ActivityStatsLogic {
    static func stats(dictation: DictationStats, meetings: MeetingStats, showsMeetings: Bool) -> [ActivityStat] {
        var stats = [
            ActivityStat(value: "\(dictation.currentStreakDays)", label: "day streak", section: .streak, help: "Open streak insights"),
            ActivityStat(value: wordCount(dictation.totalWords), label: dictation.totalWords == 1 ? "word dictated" : "words dictated",
                         section: .words, help: "Open word activity insights"),
            ActivityStat(value: String(format: "%.0f", dictation.averageWPM), label: "avg WPM", section: .pace,
                         help: "Open speaking pace insights"),
        ]
        if showsMeetings {
            stats.append(ActivityStat(value: "\(meetings.totalMeetings)", label: meetings.totalMeetings == 1 ? "meeting" : "meetings",
                                      section: .meetings, help: "Open meeting insights"))
        }
        return stats
    }

    static func wordCount(_ count: Int) -> String {
        count >= 1000 ? String(format: "%.1fk", Double(count) / 1000.0) : "\(count)"
    }
}

/// The figures as one line of gray accessories, each a quiet link into Insights.
struct ActivityStatsLine: View {
    let stats: [ActivityStat]
    let onSelect: (InsightsSection) -> Void

    var body: some View {
        HStack(spacing: rem(16)) {
            ForEach(Array(stats.enumerated()), id: \.offset) { _, stat in
                Button { onSelect(stat.section) } label: {
                    (Text(stat.value).foregroundStyle(MuesliTheme.textPrimary).fontWeight(.medium)
                        + Text(" \(stat.label)").foregroundStyle(MuesliTheme.textTertiary))
                        .font(MuesliTheme.font(size: 12))
                        .monospacedDigit()
                        .lineLimit(1)
                        .contentShape(Rectangle())
                        .accessibilityLabel(stat.text)
                }
                .buttonStyle(.plain)
                .help(stat.help)
                .accessibilityHint(stat.help)
            }
        }
        .fixedSize()
    }
}

// MARK: - 7. NOTICE
/// The invitation the action bar of the two screens carries until it is set up or dismissed.
/// Both dismissals are saved in the config, so a notice that was closed stays closed.
enum ActivityNotice: Equatable {
    case formatting, sync

    /// The Timeline invites to app formatting only; Dictations to app formatting first, then to
    /// iPhone sync once formatting is set up or skipped.
    static func current(tab: DashboardTab, formattingInvited: Bool, syncInvited: Bool) -> ActivityNotice? {
        switch tab {
        case .timeline: return formattingInvited ? .formatting : nil
        case .dictations:
            if formattingInvited { return .formatting }
            return syncInvited ? .sync : nil
        default: return nil
        }
    }

    static func formattingInvited(_ config: AppConfig) -> Bool {
        !config.dictationFormattingSetupDismissed
            && config.dictationAppFormattingRules.isEmpty
            && config.resolvedOnboardingUseCase.includesDictation
    }

    static func syncInvited(_ config: AppConfig) -> Bool {
        config.showIOSCompanionPrompt
    }
}

/// The notice drawn inside the action bar: one line with its action and a close button.
struct ActivityNoticeView: View {
    let notice: ActivityNotice
    let appState: AppState
    let controller: MuesliController

    var body: some View {
        switch notice {
        case .formatting:
            HStack(spacing: rem(8)) {
                (Text("Tip: ").foregroundStyle(MuesliTheme.textPrimary).fontWeight(.medium)
                    + Text("format words per app").foregroundStyle(MuesliTheme.textSecondary))
                    .font(MuesliTheme.font(size: 12))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .help("Prefer lowercase messages or fewer final periods? Set up formatting for your most-used apps.")
                Button { controller.openDictationFormattingSettings() } label: {
                    Text("Set up")
                        .font(MuesliTheme.font(size: 11, weight: .medium))
                        .padding(.horizontal, rem(9))
                        .frame(minHeight: rem(22))
                }
                .buttonStyle(.muesli(.secondary))
                .fixedSize()
                ActivityNoticeCloseButton(help: "Skip app formatting") { controller.dismissDictationFormattingSetup() }
            }
        case .sync:
            IPhoneBridgeCard(appState: appState, controller: controller, compact: true)
        }
    }
}

struct ActivityNoticeCloseButton: View {
    let help: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: rem(10), weight: .semibold))
                .foregroundStyle(MuesliTheme.textTertiary)
                .frame(width: rem(22), height: rem(22))
                .contentShape(Rectangle())
        }
        .buttonStyle(.muesli(.quiet))
        .help(help)
        .accessibilityLabel(help)
    }
}

// MARK: - 8. PASTE TO FRONT APP
enum FrontAppPastePolicy {
    /// Muesli hides first, so the app that was in front before it takes the paste. Until another
    /// app is in front there is nothing to paste into.
    static func canPaste(into frontBundleID: String?, ownBundleID: String?) -> Bool {
        guard let frontBundleID, !frontBundleID.isEmpty else { return false }
        return frontBundleID != ownBundleID
    }

    /// How long Muesli waits for the app behind it to come forward, in polls of 50 milliseconds.
    static let maxPolls = 20
}
