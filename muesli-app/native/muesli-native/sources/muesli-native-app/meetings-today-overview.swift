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
/// The Today band. Cards are clickable and keyboard reachable: the band is the first section of
/// the list selection, so the owner passes the selected card and handles activation.
struct TodayOverviewBand: View {
    let overview: TodayOverview
    let now: Date
    let selection: TodayCardID?
    let isRecordingActive: Bool
    let primaryLabel: (TodayCard) -> String?
    let onSelect: (TodayCardID) -> Void
    let onActivate: (TodayCardID) -> Void
    let onStop: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: rem(10)) {
            header
            if overview.isEmpty {
                HStack(spacing: rem(6)) {
                    Text(overview.emptyLine)
                        .font(MuesliTheme.callout())
                        .foregroundStyle(MuesliTheme.textSecondary)
                    if let next = overview.nextLine {
                        Text("· \(next)")
                            .font(MuesliTheme.callout())
                            .foregroundStyle(MuesliTheme.textTertiary)
                            .lineLimit(1)
                    }
                }
                .accessibilityElement(children: .combine)
            } else {
                cardStrip
                TodayDayLine(overview: overview)
                    .frame(height: rem(22))
            }
        }
        .padding(.horizontal, rem(10))
        .padding(.top, rem(12))
        .padding(.bottom, rem(4))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Today")
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: rem(8)) {
            Text("Today")
                .font(MuesliTheme.headline())
                .foregroundStyle(MuesliTheme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(overview.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(MuesliTheme.callout())
                .foregroundStyle(MuesliTheme.textSecondary)
            Spacer(minLength: rem(8))
            if !overview.isEmpty {
                Text(overview.countLine)
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .lineLimit(1)
                if let next = overview.nextLine {
                    Text("· \(next)")
                        .font(MuesliTheme.callout())
                        .foregroundStyle(MuesliTheme.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
    }

    /// The cards wrap onto as many rows as the day needs, so a busy day never runs off the edge
    /// and every card stays in view for the keyboard.
    private var cardStrip: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: rem(TodayOverviewBand.cardMinimumWidth)), spacing: rem(8), alignment: .top)],
            alignment: .leading,
            spacing: rem(8)
        ) {
            ForEach(overview.cards) { card in
                TodayCardView(
                    card: card,
                    now: now,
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

    static let cardMinimumWidth: CGFloat = 176
}

/// One meeting of the day: recorded ones slightly muted, the live one edged in coral with its
/// Stop control, and upcoming ones with their primary action.
private struct TodayCardView: View {
    let card: TodayCard
    let now: Date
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
        VStack(alignment: .leading, spacing: rem(6)) {
            HStack(spacing: rem(6)) {
                Text(timeText)
                    .font(MuesliTheme.font(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(isLive ? MuesliTheme.destructiveText : MuesliTheme.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: rem(4))
                MuesliBadge(text: badgeText, tone: tone)
            }
            Text(card.title)
                .font(MuesliTheme.font(size: 13, weight: .medium))
                .foregroundStyle(isRecorded ? MuesliTheme.textSecondary : MuesliTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
            footer
        }
        .padding(rem(10))
        .frame(maxWidth: .infinity, minHeight: rem(86), alignment: .topLeading)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium).fill(MuesliTheme.backgroundRaised)
                MuesliSelectionPlate(isSelected: isSelected, isHovering: isHovering)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium)
                .strokeBorder(borderColor, lineWidth: 1)
                .allowsHitTesting(false)
        }
        .contentShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        .onTapGesture(count: 2, perform: onActivate)
        .simultaneousGesture(TapGesture().onEnded { onSelect() })
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(card.title), \(timeText), \(badgeText)")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, onActivate)
    }

    @ViewBuilder
    private var footer: some View {
        switch card.kind {
        case .live:
            HStack(spacing: rem(6)) {
                Button(action: onStop) {
                    HStack(spacing: rem(4)) {
                        Image(systemName: "stop.fill").font(.system(size: rem(9), weight: .semibold))
                        Text("Stop").font(MuesliTheme.font(size: 12, weight: .semibold))
                    }
                    .padding(.horizontal, rem(8))
                    .frame(minHeight: rem(22))
                }
                .buttonStyle(.muesli(.recording))
                .disabled(!isRecordingActive)
                .accessibilityLabel("Stop recording")
                MuesliShortcutHint(shortcut: MeetingsBottomEdge.stopShortcut)
            }
        case .upcoming:
            HStack(spacing: rem(6)) {
                Text(primaryLabel ?? "Add to meetings")
                    .font(MuesliTheme.font(size: 12, weight: .medium))
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                if isSelected { MuesliShortcutHint(shortcut: .returnKey) }
            }
        case .recorded:
            Text(durationText)
                .font(MuesliTheme.caption())
                .monospacedDigit()
                .foregroundStyle(MuesliTheme.textTertiary)
                .lineLimit(1)
        }
    }

    /// An upcoming card counts down in its tag, so the time line keeps only the range.
    private var badgeText: String {
        guard card.kind == .upcoming else { return card.statusLabel }
        return MeetingBrowserLogic.timeUntilLabel(start: card.start, end: card.end, now: now) ?? card.statusLabel
    }

    private var tone: MuesliBadgeTone {
        switch card.kind {
        case .live: return .destructive
        case .upcoming: return .neutral
        case .recorded(let status):
            switch status {
            case .completed: return .success
            case .processing: return .warning
            case .recording, .failed: return .destructive
            case .noteOnly: return .neutral
            }
        }
    }

    private var borderColor: Color {
        if isLive { return MuesliTheme.recording }
        return isSelected ? MuesliTheme.textSecondary : MuesliTheme.surfaceBorder
    }

    private var timeText: String {
        let start = card.start.formatted(date: .omitted, time: .shortened)
        switch card.kind {
        case .upcoming:
            return "\(start)–\(card.end.formatted(date: .omitted, time: .shortened))"
        case .live:
            return start
        case .recorded:
            return start
        }
    }

    private var durationText: String {
        MeetingsListFormatting.duration(card.end.timeIntervalSince(card.start)) ?? "No recording"
    }
}

/// The thin line under the cards: one mark per meeting across the drawn hours and the current
/// time as a coral tick, with the first and last hour at its ends.
private struct TodayDayLine: View {
    let overview: TodayOverview

    var body: some View {
        VStack(spacing: rem(3)) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(MuesliTheme.surfaceBorder).frame(height: rem(2))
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
            HStack {
                Text(overview.windowStart.formatted(date: .omitted, time: .shortened))
                Spacer()
                Text(overview.windowEnd.formatted(date: .omitted, time: .shortened))
            }
            .font(MuesliTheme.metadata())
            .monospacedDigit()
            .foregroundStyle(MuesliTheme.textTertiary)
        }
        .accessibilityHidden(true)
    }

    private func spanColor(_ kind: TodayCard.Kind) -> Color {
        switch kind {
        case .live: return MuesliTheme.recording
        case .upcoming: return MuesliTheme.accent.opacity(MuesliTheme.opacityStrong)
        case .recorded: return MuesliTheme.textTertiary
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
}
