// ───────────────────────────────────────────────────────────────
// MODULE: Meetings Today Overview
// ───────────────────────────────────────────────────────────────
// The band at the top of the Meetings list: every meeting of the current local day as a small
// card in time order (recorded, live and coming up), a count line and a thin day line.
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. MODEL
enum TodayCardID: Hashable {
    case meeting(Int64)
    case event(String)
}

struct TodayCard: Identifiable, Equatable {
    enum Kind: Equatable {
        case recorded(MeetingStatus)
        case live
        case upcoming
    }

    let id: TodayCardID
    let kind: Kind
    let title: String
    let start: Date
    let end: Date
    /// The calendar event behind an upcoming card, for its join and folder actions.
    var event: UnifiedCalendarEvent? = nil

    var statusLabel: String {
        switch kind {
        case .live: return "Recording"
        case .upcoming: return "Coming up"
        case .recorded(let status): return TodayOverviewLogic.statusLabel(for: status)
        }
    }
}

/// Where one card sits on the day line, as fractions of the drawn window.
struct TodaySpan: Equatable {
    let id: TodayCardID
    let start: Double
    let end: Double
    let kind: TodayCard.Kind
}

struct TodayOverview: Equatable {
    let day: Date
    let cards: [TodayCard]
    let recordedCount: Int
    let liveCount: Int
    let upcomingCount: Int
    let windowStart: Date
    let windowEnd: Date
    let nowFraction: Double
    let spans: [TodaySpan]
    /// The next calendar event after today, named when nothing more is coming up today.
    let nextLine: String?

    var isEmpty: Bool { cards.isEmpty }

    var countLine: String {
        TodayOverviewLogic.countLine(recorded: recordedCount, live: liveCount, upcoming: upcomingCount)
    }

    var emptyLine: String { "Nothing today yet" }
}

// MARK: - 3. LOGIC
enum TodayOverviewLogic {
    /// A live recording older than this is a leftover, not a meeting of today.
    static let liveHorizon: TimeInterval = 24 * 3_600

    static func overview(
        meetings: [MeetingRecord],
        upcoming: [UnifiedCalendarEvent],
        now: Date,
        calendar: Calendar
    ) -> TodayOverview {
        let day = calendar.startOfDay(for: now)
        var cards: [TodayCard] = []
        var todaysMeetings: [MeetingRecord] = []

        for meeting in meetings {
            guard let start = MeetingBrowserLogic.parseDate(meeting.startTime) else { continue }
            if meeting.status == .recording {
                // A recording runs until it stops, so it counts as today while it is live.
                guard start <= now, now.timeIntervalSince(start) < liveHorizon else { continue }
                cards.append(TodayCard(id: .meeting(meeting.id), kind: .live, title: meeting.title,
                                       start: start, end: max(now, start)))
                todaysMeetings.append(meeting)
                continue
            }
            guard calendar.isDate(start, inSameDayAs: now) else { continue }
            cards.append(TodayCard(id: .meeting(meeting.id), kind: .recorded(meeting.status), title: meeting.title,
                                   start: start, end: start.addingTimeInterval(max(0, meeting.durationSeconds))))
            todaysMeetings.append(meeting)
        }

        for event in upcoming where !event.isAllDay
            && calendar.isDate(event.startDate, inSameDayAs: now)
            && event.endDate > now
            && !isRecorded(event, among: todaysMeetings) {
            cards.append(TodayCard(id: .event(event.id), kind: .upcoming, title: event.title,
                                   start: event.startDate, end: event.endDate, event: event))
        }

        cards.sort { lhs, rhs in
            if lhs.start != rhs.start { return lhs.start < rhs.start }
            return order(lhs.id) < order(rhs.id)
        }

        let recorded = cards.filter { if case .recorded = $0.kind { return true }; return false }.count
        let live = cards.filter { $0.kind == .live }.count
        let coming = cards.filter { $0.kind == .upcoming }.count
        let window = dayWindow(cards: cards, now: now, day: day, calendar: calendar)
        let length = max(1, window.end.timeIntervalSince(window.start))
        func fraction(_ date: Date) -> Double {
            min(1, max(0, date.timeIntervalSince(window.start) / length))
        }
        let spans = cards.map { card in
            TodaySpan(id: card.id, start: fraction(card.start), end: fraction(card.end), kind: card.kind)
        }
        let nextLine = coming == 0 ? nextEventLine(upcoming: upcoming, now: now, calendar: calendar) : nil

        return TodayOverview(
            day: day, cards: cards, recordedCount: recorded, liveCount: live, upcomingCount: coming,
            windowStart: window.start, windowEnd: window.end, nowFraction: fraction(now),
            spans: spans, nextLine: nextLine
        )
    }

    /// "3 recorded · 1 live · 1 coming up", leaving out the parts that are zero.
    static func countLine(recorded: Int, live: Int, upcoming: Int) -> String {
        var parts: [String] = []
        if recorded > 0 { parts.append("\(recorded) recorded") }
        if live > 0 { parts.append("\(live) live") }
        if upcoming > 0 { parts.append("\(upcoming) coming up") }
        return parts.isEmpty ? "No meetings" : parts.joined(separator: " · ")
    }

    static func statusLabel(for status: MeetingStatus) -> String {
        switch status {
        case .completed: return "Notes ready"
        case .processing: return "Processing"
        case .recording: return "Recording"
        case .noteOnly: return "Note"
        case .failed: return "Failed"
        }
    }

    /// The hours the day line draws: the working day from 8:00 to 18:00, widened to whole hours
    /// so every card and the current time fit.
    static func dayWindow(cards: [TodayCard], now: Date, day: Date, calendar: Calendar) -> (start: Date, end: Date) {
        let defaultStart = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: day) ?? day
        let defaultEnd = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: day) ?? day.addingTimeInterval(18 * 3_600)
        let earliest = ([defaultStart, now] + cards.map(\.start)).min() ?? defaultStart
        let latest = ([defaultEnd, now] + cards.map(\.end)).max() ?? defaultEnd
        let startHour = calendar.dateInterval(of: .hour, for: earliest)?.start ?? earliest
        var endHour = calendar.dateInterval(of: .hour, for: latest)?.start ?? latest
        if endHour < latest { endHour = endHour.addingTimeInterval(3_600) }
        let dayStart = calendar.startOfDay(for: now)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(86_400)
        return (max(startHour, dayStart), min(max(endHour, startHour.addingTimeInterval(3_600)), dayEnd))
    }

    /// "Next: Title, tomorrow 09:00" for the first event after today, or nil when there is none.
    static func nextEventLine(upcoming: [UnifiedCalendarEvent], now: Date, calendar: Calendar) -> String? {
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) else { return nil }
        guard let next = upcoming
            .filter({ !$0.isAllDay && $0.startDate >= tomorrow })
            .min(by: { $0.startDate < $1.startDate }) else { return nil }
        let time = next.startDate.formatted(date: .omitted, time: .shortened)
        if calendar.isDate(next.startDate, inSameDayAs: tomorrow) {
            return "Next: \(next.title), tomorrow \(time)"
        }
        let date = next.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return "Next: \(next.title), \(date) \(time)"
    }

    /// A calendar event someone already recorded or noted shows once, as its meeting.
    private static func isRecorded(_ event: UnifiedCalendarEvent, among meetings: [MeetingRecord]) -> Bool {
        let identity = event.resolvedCalendarOccurrence.identityKey
        return meetings.contains { meeting in
            meeting.calendarEventID == event.id || meeting.calendarOccurrence?.identityKey == identity
        }
    }

    private static func order(_ id: TodayCardID) -> String {
        switch id {
        case .meeting(let value): return "0-\(value)"
        case .event(let value): return "1-\(value)"
        }
    }
}

/// What an upcoming card offers on Return. With no recording running it is the join default
/// action from Settings. While a recording runs or starts no second one can begin, so the card
/// keeps the part of that default that does not record: a join default still opens the call
/// (Join Only), and a transcribe-only default adds the event to the meetings instead.
enum TodayEventPrimary: Equatable {
    case join(MeetingJoinDefaultAction)
    case addToMeetings

    var label: String {
        switch self {
        case .join(let action): return action.buttonLabel
        case .addToMeetings: return "Add to meetings"
        }
    }

    static func resolve(
        hasMeetingURL: Bool,
        joinDefault: MeetingJoinDefaultAction,
        isRecordingBusy: Bool
    ) -> TodayEventPrimary {
        guard hasMeetingURL else { return .addToMeetings }
        let armed = joinDefault.resolved(hasJoinAndRecord: true, hasJoinOnly: true)
        guard isRecordingBusy else { return .join(armed) }
        switch armed {
        case .joinAndRecord, .joinOnly: return .join(.joinOnly)
        case .recordOnly: return .addToMeetings
        }
    }

    /// The other join actions the action panel lists beside the primary one. While a recording
    /// runs only Join Only can start, so nothing that records is offered.
    static func alternatives(
        hasMeetingURL: Bool,
        joinDefault: MeetingJoinDefaultAction,
        isRecordingBusy: Bool
    ) -> [MeetingJoinDefaultAction] {
        guard hasMeetingURL else { return [] }
        let primary = resolve(hasMeetingURL: true, joinDefault: joinDefault, isRecordingBusy: isRecordingBusy)
        let candidates: [MeetingJoinDefaultAction] = isRecordingBusy
            ? [.joinOnly]
            : joinDefault.availableAlternatives(hasJoinAndRecord: true, hasJoinOnly: true)
        return candidates.filter { primary != .join($0) }
    }
}

// MARK: - 4. ENVIRONMENT
private struct MeetingsTodayNowKey: EnvironmentKey {
    static let defaultValue: Date? = nil
}

extension EnvironmentValues {
    /// A fixed moment for the Today band and the day headers. Nil follows the clock; the
    /// screenshot reference sets it so its invented meetings fall on the drawn day.
    var meetingsTodayNow: Date? {
        get { self[MeetingsTodayNowKey.self] }
        set { self[MeetingsTodayNowKey.self] = newValue }
    }
}

// MARK: - 5. BAND
/// The Today band, the full-width header of the Meetings list. Cards are clickable and keyboard
/// reachable: the band is the first section of the list selection, so the owner passes the
/// selected card and handles activation.
struct TodayOverviewBand: View {
    let overview: TodayOverview
    let now: Date
    let selection: TodayCardID?
    let isRecordingActive: Bool
    /// How many cards share one row at most: as many as fit the band, never more than the day has.
    var columns: Int = TodayOverviewBand.maximumColumns
    let primaryLabel: (TodayCard) -> String?
    let onSelect: (TodayCardID) -> Void
    let onActivate: (TodayCardID) -> Void
    let onStop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.bottom, rem(8))
            if overview.isEmpty {
                HStack(spacing: rem(6)) {
                    Text(overview.emptyLine)
                        .font(MuesliTheme.font(size: 12))
                        .foregroundStyle(MuesliTheme.textSecondary)
                    if let next = overview.nextLine {
                        Text("· \(next)")
                            .font(MuesliTheme.font(size: 12))
                            .foregroundStyle(MuesliTheme.textTertiary)
                            .lineLimit(1)
                    }
                }
                .accessibilityElement(children: .combine)
            } else {
                cardStrip
                TodayDayLine(overview: overview)
                    .padding(.top, rem(10))
                    .padding(.bottom, rem(2))
            }
        }
        .padding(.horizontal, rem(16))
        .padding(.vertical, rem(12))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Today")
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: rem(10)) {
            Text("Today")
                .font(MuesliTheme.font(size: 14, weight: .semibold))
                .foregroundStyle(MuesliTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(overview.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(MuesliTheme.font(size: 12))
                .foregroundStyle(MuesliTheme.textTertiary)
            if !overview.isEmpty {
                Text(overview.countLine)
                    .font(MuesliTheme.font(size: 12))
                    .foregroundStyle(MuesliTheme.textTertiary)
                    .lineLimit(1)
                if let next = overview.nextLine {
                    Text("· \(next)")
                        .font(MuesliTheme.font(size: 12))
                        .foregroundStyle(MuesliTheme.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            Spacer(minLength: rem(8))
            if !overview.isEmpty {
                HStack(spacing: rem(6)) {
                    MuesliShortcutHint(shortcut: MeetingsBottomEdge.todayShortcut)
                    Text("jump to today")
                        .font(MuesliTheme.font(size: 12))
                        .foregroundStyle(MuesliTheme.textTertiary)
                        .lineLimit(1)
                }
                .fixedSize()
            }
        }
    }

    /// One row of up to five cards, then another row of five, so a busy day never runs off the
    /// edge and every card stays in view for the keyboard.
    private var cardStrip: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: rem(8), alignment: .top),
                           count: max(1, min(columns, Self.maximumColumns, max(overview.cards.count, Self.minimumColumns)))),
            alignment: .leading,
            spacing: rem(8)
        ) {
            ForEach(overview.cards) { card in
                TodayCardView(
                    card: card,
                    now: now,
                    isNext: card.id == nextCardID,
                    isSelected: selection == card.id,
                    isRecordingActive: isRecordingActive,
                    primaryLabel: primaryLabel(card),
                    onSelect: { onSelect(card.id) },
                    onActivate: { onActivate(card.id) },
                    onStop: onStop
                )
                .id(card.id)
            }
        }
    }

    static let maximumColumns = 8
    static let cardMinimumWidth: CGFloat = 132
    /// A quiet day keeps cards at a fifth of the band, so one meeting does not stretch edge to edge.
    static let minimumColumns = 5

    /// The first meeting still to come, which takes the brighter edge.
    private var nextCardID: TodayCardID? {
        overview.cards.first { $0.kind == .upcoming }?.id
    }

    /// The cards a row holds at a band width: as many as keep each card readable. The owner
    /// passes no more than the day has, so a day of five fills one row edge to edge.
    static func columns(forWidth width: CGFloat) -> Int {
        let inner = width - 2 * 16
        let fit = Int(((inner + 8) / (cardMinimumWidth + 8)).rounded(.down))
        return max(1, min(maximumColumns, fit))
    }
}

/// One meeting of the day: a time line, the title and a footer with its state. Recorded ones are
/// muted, the live one is edged in coral with Stop, and upcoming ones name their Return action.
private struct TodayCardView: View {
    let card: TodayCard
    let now: Date
    var isNext = false
    let isSelected: Bool
    let isRecordingActive: Bool
    let primaryLabel: String?
    let onSelect: () -> Void
    let onActivate: () -> Void
    let onStop: () -> Void
    @State private var isHovering = false

    private var isLive: Bool { card.kind == .live }
    private var isRecorded: Bool { if case .recorded = card.kind { return true }; return false }

    var body: some View {
        VStack(alignment: .leading, spacing: rem(3)) {
            Text(timeText)
                .font(MuesliTheme.font(size: 12))
                .monospacedDigit()
                .foregroundStyle(isLive ? MuesliTheme.destructiveText : MuesliTheme.textTertiary)
                .lineLimit(1)
            Text(card.title)
                .font(MuesliTheme.font(size: 12, weight: .medium))
                .foregroundStyle(MuesliTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
            footer
                .padding(.top, rem(2))
        }
        .padding(.horizontal, rem(10))
        .padding(.vertical, rem(8))
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: rem(10)).fill(Color.white.opacity(0.05))
                RoundedRectangle(cornerRadius: rem(10)).fill(fill).padding(.top, MuesliControlDepth.lipHeight)
                if isHovering && !isSelected {
                    RoundedRectangle(cornerRadius: rem(10)).fill(MuesliTheme.backgroundHover)
                }
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: rem(10))
                .strokeBorder(borderColor, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .opacity(isRecorded && !isSelected ? 0.75 : 1)
        .contentShape(RoundedRectangle(cornerRadius: rem(10)))
        .onTapGesture(count: 2, perform: onActivate)
        .simultaneousGesture(TapGesture().onEnded { onSelect() })
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(card.title), \(accessibilityTime), \(card.statusLabel)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, onActivate)
    }

    @ViewBuilder
    private var footer: some View {
        switch card.kind {
        case .live:
            // A narrow card keeps the key cap and drops the word, so nothing wraps.
            ViewThatFits(in: .horizontal) {
                liveFooter(showsStopLabel: true)
                liveFooter(showsStopLabel: false)
            }
        case .upcoming:
            HStack(spacing: rem(6)) {
                Text(primaryLabel ?? "Add to meetings")
                    .font(MuesliTheme.font(size: 11))
                    .foregroundStyle(MuesliTheme.textTertiary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                MuesliShortcutHint(shortcut: .returnKey)
            }
        case .recorded(let status):
            MuesliBadge(text: card.statusLabel, tone: status == .processing ? .warning : (status == .failed ? .destructive : .neutral),
                        neutralInk: MuesliTheme.textSecondary)
        }
    }

    private func liveFooter(showsStopLabel: Bool) -> some View {
        HStack(spacing: rem(6)) {
            MuesliBadge(text: "● Recording", tone: .destructive)
                .fixedSize()
            Button(action: onStop) {
                HStack(spacing: rem(4)) {
                    if showsStopLabel {
                        Text("Stop")
                            .font(MuesliTheme.font(size: 11))
                            .foregroundStyle(MuesliTheme.textTertiary)
                            .fixedSize()
                    }
                    MuesliShortcutHint(shortcut: MeetingsBottomEdge.stopShortcut)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!isRecordingActive)
            .help("Stop recording")
            .accessibilityLabel("Stop recording")
        }
    }

    private var fill: Color {
        if isLive { return MuesliTheme.recording.opacity(0.08) }
        return isSelected ? MuesliTheme.backgroundHover : MuesliTheme.backgroundBase
    }

    private var borderColor: Color {
        if isLive { return MuesliTheme.recording.opacity(0.45) }
        if isSelected { return MuesliTheme.textTertiary }
        return isNext ? MuesliTheme.borderStrong : MuesliTheme.listBorder
    }

    private var timeText: String {
        let start = card.start.formatted(date: .omitted, time: .shortened)
        switch card.kind {
        case .upcoming:
            return "\(start) to \(card.end.formatted(date: .omitted, time: .shortened))"
        case .live:
            let minutes = max(0, Int(now.timeIntervalSince(card.start) / 60))
            return "\(start) · live \(minutes)m"
        case .recorded:
            guard let duration = MeetingsListFormatting.shortDuration(card.end.timeIntervalSince(card.start)) else { return start }
            return "\(start) · \(duration)"
        }
    }

    /// The countdown the card no longer draws stays in what VoiceOver reads.
    private var accessibilityTime: String {
        guard card.kind == .upcoming,
              let until = MeetingBrowserLogic.timeUntilLabel(start: card.start, end: card.end, now: now) else { return timeText }
        return "\(timeText), \(until)"
    }
}

/// The thin line under the cards: one mark per meeting across the drawn hours and the current
/// time as a coral tick.
private struct TodayDayLine: View {
    let overview: TodayOverview

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(MuesliTheme.listHairline).frame(height: rem(4))
                ForEach(Array(overview.spans.enumerated()), id: \.offset) { _, span in
                    Capsule()
                        .fill(spanColor(span.kind))
                        .frame(width: max(rem(4), (span.end - span.start) * width), height: rem(4))
                        .offset(x: span.start * width)
                }
                Capsule()
                    .fill(MuesliTheme.recording)
                    .frame(width: rem(2), height: rem(10))
                    .offset(x: min(max(0, overview.nowFraction * width - rem(1)), width - rem(2)))
            }
            .frame(height: rem(10))
        }
        .frame(height: rem(10))
        .accessibilityHidden(true)
    }

    private func spanColor(_ kind: TodayCard.Kind) -> Color {
        switch kind {
        case .live: return MuesliTheme.recording
        case .upcoming: return MuesliTheme.borderStrong
        case .recorded: return MuesliTheme.onAccent
        }
    }
}

// MARK: - 6. FORMATTING
enum MeetingsListFormatting {
    /// "25 min" or "1 h 5 min"; nil for a meeting with no recorded length, such as a note.
    static func duration(_ seconds: Double) -> String? {
        let minutes = Int((seconds / 60).rounded())
        guard seconds >= 30 else { return nil }
        if minutes < 60 { return "\(max(1, minutes)) min" }
        let remainder = minutes % 60
        return remainder == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(remainder) min"
    }

    /// "25m" or "1h 5m", the compact length a list accessory and a Today card show.
    static func shortDuration(_ seconds: Double) -> String? {
        let minutes = Int((seconds / 60).rounded())
        guard seconds >= 30 else { return nil }
        if minutes < 60 { return "\(max(1, minutes))m" }
        let remainder = minutes % 60
        return remainder == 0 ? "\(minutes / 60)h" : "\(minutes / 60)h \(remainder)m"
    }
}
