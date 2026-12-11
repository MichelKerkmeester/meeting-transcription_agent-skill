// ───────────────────────────────────────────────────────────────
// MODULE: Meetings View
// ───────────────────────────────────────────────────────────────
import SwiftUI
import MuesliCore

enum MeetingBrowserFilter: Hashable {
    case all, last2Days, lastWeek, last2Weeks, lastMonth, last3Months

    var label: String {
        switch self {
        case .all: return "All time"
        case .last2Days: return "Last 2 days"
        case .lastWeek: return "Last week"
        case .last2Weeks: return "Last 2 weeks"
        case .lastMonth: return "Last month"
        case .last3Months: return "Last 3 months"
        }
    }
}

enum MeetingBrowserSort: Hashable {
    case newestFirst
    case oldestFirst

    var label: String {
        switch self {
        case .newestFirst: return "Newest first"
        case .oldestFirst: return "Oldest first"
        }
    }
}

struct MeetingBrowserPresentation {
    let meetings: [MeetingRecord]
    let meetingIDsWithFollowUps: Set<Int64>
}

struct MeetingDayGroup: Identifiable, Equatable {
    let id: Date
    let header: String
    let meetings: [MeetingRecord]

    // MeetingRecord carries no Equatable conformance, so the meeting ids are compared.
    // They are the part of the row list a redraw can meaningfully observe.
    static func == (lhs: MeetingDayGroup, rhs: MeetingDayGroup) -> Bool {
        lhs.id == rhs.id
            && lhs.header == rhs.header
            && lhs.meetings.map(\.id) == rhs.meetings.map(\.id)
    }
}

enum MeetingBrowserLogic {

    enum MeetingsEmptyStateAction: Equatable {
        case clearFilters
        case quickNote
        case importAudio
    }

    static func availableFilters(
        for meetings: [MeetingRecord],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [MeetingBrowserFilter] {
        var filters: [MeetingBrowserFilter] = [.all]
        let oldestDate = meetings.compactMap { parseDate($0.startTime) }.min()

        guard let oldest = oldestDate else { return filters }
        let daysSinceOldest = calendar.dateComponents([.day], from: oldest, to: now).day ?? 0

        if daysSinceOldest >= 1 { filters.append(.last2Days) }
        if daysSinceOldest >= 3 { filters.append(.lastWeek) }
        if daysSinceOldest >= 8 { filters.append(.last2Weeks) }
        if daysSinceOldest >= 15 { filters.append(.lastMonth) }
        if daysSinceOldest >= 31 { filters.append(.last3Months) }

        return filters
    }

    static func filteredMeetings(
        from meetings: [MeetingRecord],
        filter: MeetingBrowserFilter,
        sort: MeetingBrowserSort,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [MeetingRecord] {
        presentation(
            from: meetings,
            filter: filter,
            sort: sort,
            now: now,
            calendar: calendar
        ).meetings
    }

    static func presentation(
        from meetings: [MeetingRecord],
        filter: MeetingBrowserFilter,
        sort: MeetingBrowserSort,
        titleQuery: String = "",
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> MeetingBrowserPresentation {
        let threshold = threshold(for: filter, now: now, calendar: calendar)
        let normalizedTitleQuery = titleQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        var meetingIDsWithFollowUps = Set<Int64>()
        var filtered: [MeetingRecord] = []

        for meeting in meetings {
            if let followUpToID = meeting.followUpToID {
                meetingIDsWithFollowUps.insert(followUpToID)
            }
            if isAfterThreshold(meeting, threshold: threshold),
               matchesTitleQuery(meeting, query: normalizedTitleQuery) {
                filtered.append(meeting)
            }
        }

        // Parse each start time once. Parsing inside the comparator costs
        // O(n log n) ISO8601 parses, which is seconds of CPU for a few hundred rows.
        let dated = filtered.map { ($0, parseDate($0.startTime) ?? Date.distantPast) }
        let sorted = dated.sorted { lhs, rhs in
            switch sort {
            case .newestFirst:
                return lhs.1 > rhs.1
            case .oldestFirst:
                return lhs.1 < rhs.1
            }
        }.map(\.0)

        return MeetingBrowserPresentation(
            meetings: sorted,
            meetingIDsWithFollowUps: meetingIDsWithFollowUps
        )
    }

    /// A filter that hides every meeting is an invitation to undo it, while a scope
    /// that truly holds no meetings is an invitation to create one.
    static func emptyStateActions(hasFilters: Bool) -> [MeetingsEmptyStateAction] {
        hasFilters ? [.clearFilters] : [.quickNote, .importAudio]
    }

    /// The wait until an upcoming event starts, rounded up to the next minute so a
    /// running countdown never reads zero while the meeting is still ahead. Nil keeps
    /// the row quiet for events too far out to count down and for events already over.
    static func timeUntilLabel(start: Date, end: Date, now: Date) -> String? {
        if now >= end { return nil }
        if start <= now { return "now" }

        let minutes = Int((start.timeIntervalSince(now) / 60).rounded(.up))
        if minutes < 60 { return "in \(minutes) min" }
        if minutes > 720 { return nil }

        let hours = minutes / 60
        let remainder = minutes % 60
        return remainder == 0 ? "in \(hours) h" : "in \(hours) h \(remainder) min"
    }

    static func dayGroups(
        _ meetings: [MeetingRecord],
        now: Date,
        calendar: Calendar
    ) -> [MeetingDayGroup] {
        var groups: [MeetingDayGroup] = []
        var currentStart: Date?
        var currentMeetings: [MeetingRecord] = []

        func appendCurrentGroup() {
            guard let currentStart else { return }
            groups.append(MeetingDayGroup(
                id: currentStart,
                header: dayHeader(for: currentStart, now: now, calendar: calendar),
                meetings: currentMeetings
            ))
        }

        for meeting in meetings {
            // An unparseable start time still needs a home; distantPast comes after
            // every real day and keeps the input order the caller already chose.
            let date = parseDate(meeting.startTime) ?? Date.distantPast
            let start = calendar.startOfDay(for: date)
            if start != currentStart {
                appendCurrentGroup()
                currentStart = start
                currentMeetings = []
            }
            currentMeetings.append(meeting)
        }
        appendCurrentGroup()

        return groups
    }

    private static func dayHeader(for day: Date, now: Date, calendar: Calendar) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(day, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        return day.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }

    private static func matchesTitleQuery(_ meeting: MeetingRecord, query: String) -> Bool {
        guard !query.isEmpty else { return true }
        return meeting.title.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    private static func threshold(
        for filter: MeetingBrowserFilter,
        now: Date,
        calendar: Calendar
    ) -> Date? {
        switch filter {
        case .all:
            return nil
        case .last2Days:
            return calendar.date(byAdding: .day, value: -2, to: now)
        case .lastWeek:
            return calendar.date(byAdding: .day, value: -7, to: now)
        case .last2Weeks:
            return calendar.date(byAdding: .day, value: -14, to: now)
        case .lastMonth:
            return calendar.date(byAdding: .month, value: -1, to: now)
        case .last3Months:
            return calendar.date(byAdding: .month, value: -3, to: now)
        }
    }

    private static func isAfterThreshold(_ meeting: MeetingRecord, threshold: Date?) -> Bool {
        guard let threshold else { return true }
        guard let date = parseDate(meeting.startTime) else { return false }
        return date >= threshold
    }

    // Start times repeat on every render of the list, the timeline and the filter
    // menu, and each uncached parse is an ICU call. Only strings with an explicit
    // UTC offset are cached: a local-time string means a different instant when the
    // system time zone changes. Failed parses are not cached.
    private static let parsedDates = NSCache<NSString, NSDate>()
    private static let localParserLock = NSLock()

    static func parseDate(_ raw: String) -> Date? {
        let key = raw as NSString
        if let cached = parsedDates.object(forKey: key) { return cached as Date }
        if let parsed = isoParsers.lazy.compactMap({ $0.date(from: raw) }).first {
            parsedDates.setObject(parsed as NSDate, forKey: key)
            return parsed
        }
        // Local timestamps follow the current zone; refresh and parse atomically
        // because background exports share these formatters with the meeting list.
        localParserLock.lock()
        defer { localParserLock.unlock() }
        let timeZone = TimeZone.current
        for parser in localParsers {
            if parser.timeZone != timeZone { parser.timeZone = timeZone }
            if let parsed = parser.date(from: raw) { return parsed }
        }
        return nil
    }

    static func formatStartTime(
        _ raw: String,
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        guard let date = parseDate(raw) else {
            return formatStartTimeFallback(raw)
        }
        return startTimeFormatter(locale: locale, timeZone: timeZone).string(from: date)
    }

    // DateFormatter construction loads ICU symbol tables, which dominated list
    // rendering when every row built its own. One formatter per locale and zone.
    private static let startTimeFormatterLock = NSLock()
    nonisolated(unsafe) private static var startTimeFormatters: [String: DateFormatter] = [:]

    // The 12/24-hour preference can change without changing the locale identifier,
    // so the identifier key alone would keep serving a stale clock format.
    private static let localeChangeObserver: NSObjectProtocol = NotificationCenter.default.addObserver(
        forName: NSLocale.currentLocaleDidChangeNotification,
        object: nil,
        queue: nil
    ) { _ in
        startTimeFormatterLock.lock()
        startTimeFormatters.removeAll()
        startTimeFormatterLock.unlock()
    }

    private static func startTimeFormatter(locale: Locale, timeZone: TimeZone) -> DateFormatter {
        _ = localeChangeObserver
        let key = "\(locale.identifier)|\(timeZone.identifier)"
        startTimeFormatterLock.lock()
        defer { startTimeFormatterLock.unlock() }
        if let cached = startTimeFormatters[key] { return cached }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        startTimeFormatters[key] = formatter
        return formatter
    }

    private static func formatStartTimeFallback(_ raw: String) -> String {
        let clean = raw.replacingOccurrences(of: "T", with: " ")
        if clean.count > 16 {
            return String(clean.prefix(16))
        }
        return clean
    }

    private static let isoParsers: [ISO8601DateFormatter] = {
        let iso1 = ISO8601DateFormatter()
        iso1.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let iso2 = ISO8601DateFormatter()
        iso2.formatOptions = [.withInternetDateTime]
        return [iso1, iso2]
    }()

    private static let localParsers: [DateFormatter] = {
        let local1: DateFormatter = {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = .current
            f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSS"
            return f
        }()
        let local2: DateFormatter = {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = .current
            f.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
            return f
        }()
        return [local1, local2]
    }()
}

struct MeetingsView: View {
    let appState: AppState
    let controller: MuesliController
    /// Shared with the dashboard, which draws the bottom edge of the list.
    var chrome = MeetingsListChrome()
    @Environment(\.meetingsTodayNow) private var fixedNow
    @Environment(\.meetingsListOpenPanel) private var openPanelOnAppear
    @State private var isGranolaImportPresented = false
    @State private var selectedFilter: MeetingBrowserFilter = .all
    @State private var titleQuery = ""
    @State private var selectedSort: MeetingBrowserSort = .newestFirst
    @FocusState private var titleQueryFocused: Bool
    // Bumped when the system locale changes so cached start-time labels redraw.
    @State private var localeChangeVersion = 0
    @State private var listSelection: MeetingsListItemID?
    @State private var scrollTarget: MeetingsListItemID?
    @State private var actionPanelOpen = false
    @State private var actionQuery = ""
    @State private var actionSelection: String?
    @State private var actionPages: [ActionPage] = []
    @State private var toast: String?
    @State private var toastGeneration = 0
    @State private var renameTarget: MeetingRecord?
    @State private var renameText = ""
    @State private var deleteTarget: MeetingRecord?
    @State private var newFolderTarget: MeetingRecord?
    @State private var newFolderName = ""

    /// A second page of the action panel, such as the folder list of a move.
    private struct ActionPage {
        let title: String
        let sections: [MuesliActionSection]
    }

    /// Everything the keyboard, the action panel and the bottom bar read from one render.
    private struct ListContext {
        let order: [MeetingsListItemID]
        let selection: MeetingsListItemID?
        let selectedMeeting: MeetingRecord?
        let selectedEvent: UnifiedCalendarEvent?
        let meetingCount: Int
        let showsPane: Bool
    }

    private var scopedMeetings: [MeetingRecord] {
        appState.meetingRows
    }

    private var browserPresentation: MeetingBrowserPresentation {
        MeetingBrowserLogic.presentation(
            from: scopedMeetings,
            filter: selectedFilter,
            sort: selectedSort,
            titleQuery: titleQuery
        )
    }

    private var currentScopeName: String {
        guard let folderID = appState.selectedFolderID else { return "Meetings" }
        return appState.folders.first(where: { $0.id == folderID })?.name ?? "Meetings"
    }

    private var currentDocumentMeeting: MeetingRecord? {
        guard case let .document(id) = appState.meetingsNavigationState else { return nil }
        if appState.selectedMeetingID == id, let selectedMeeting = appState.selectedMeeting {
            return selectedMeeting
        }
        return controller.meeting(id: id)
    }

    var body: some View {
        Group {
            if let meeting = currentDocumentMeeting {
                let onBack = {
                    if appState.meetingChatDocumentTarget != nil { controller.returnToMeetingChat() }
                    else { controller.showMeetingsHome(folderID: appState.selectedFolderID) }
                }
                MeetingDetailView(
                    meeting: meeting,
                    controller: controller,
                    appState: appState,
                    onBack: onBack,
                    backLabel: appState.meetingChatDocumentTarget != nil ? (appState.meetingSourceReturnsToTimeTurner ? "Back to Time Turner" : "Back to Chat") : "Back to Meetings"
                )
                .id(meeting.id)
                // Escape goes back to the list only while no text input holds the keyboard,
                // so an editor, a find field or a picker keeps its own Escape.
                .muesliKeyMonitor(isActive: true) { command, focus in
                    guard command == .escape, focus == .none else { return false }
                    onBack()
                    return true
                }
            } else {
                browserView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MuesliTheme.backgroundBase)
        .sheet(isPresented: $isGranolaImportPresented) {
            GranolaImportView(controller: controller)
        }
        .sheet(
            isPresented: Binding(
                get: { appState.isMeetingTemplatesManagerPresented },
                set: { appState.isMeetingTemplatesManagerPresented = $0 }
            )
        ) {
            MeetingTemplatesManagerView(
                appState: appState,
                controller: controller,
                onClose: { appState.isMeetingTemplatesManagerPresented = false }
            )
        }
    }

    // MARK: - 1. BROWSER

    @ViewBuilder
    private var browserView: some View {
        if chrome.showsPeople {
            peopleView
        } else {
            listView
        }
    }

    /// The People directory keeps the page layout, and the dashboard docks the composer under it.
    private var peopleView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing24) {
                MuesliSegmentedSwitch(
                    options: [false, true],
                    selection: Binding(get: { chrome.showsPeople }, set: { chrome.showsPeople = $0 }),
                    accessibilityLabel: "Meetings view",
                    title: { $0 ? "People" : "Meetings" }
                )
                .frame(maxWidth: .infinity, alignment: .center)
                MeetingPeopleDirectory(controller: controller)
            }
            .muesliPage()
        }
    }

    private var listView: some View {
        let now = fixedNow ?? Date()
        let presentation = browserPresentation
        let groups = MeetingBrowserLogic.dayGroups(presentation.meetings, now: now, calendar: .current)
        let today = showsToday ? TodayOverviewLogic.overview(
            meetings: scopedMeetings,
            upcoming: appState.visibleUpcomingCalendarEvents,
            now: now,
            calendar: .current
        ) : nil
        let order = MeetingsListLogic.order(today: today, groups: groups)
        let selection = MeetingsListLogic.effectiveSelection(listSelection, order: order)

        return GeometryReader { proxy in
            // An empty list has nothing to detail, so the pane only takes room beside items.
            let showsPane = MeetingsListLogic.showsDetailPane(width: proxy.size.width) && !order.isEmpty
            let context = ListContext(
                order: order,
                selection: selection,
                selectedMeeting: selection?.meetingID.flatMap { id in scopedMeetings.first { $0.id == id } },
                selectedEvent: selection?.eventID.flatMap { id in today?.cards.first { $0.id == .event(id) }?.event },
                meetingCount: presentation.meetings.count,
                showsPane: showsPane
            )
            VStack(spacing: 0) {
                searchRow
                Rectangle().fill(MuesliTheme.surfaceBorder).frame(height: 1)
                HStack(spacing: 0) {
                    listScroll(presentation: presentation, groups: groups, today: today, context: context)
                    if showsPane {
                        Rectangle().fill(MuesliTheme.surfaceBorder).frame(width: 1)
                        MeetingsDetailPane(
                            meeting: context.selectedMeeting,
                            event: context.selectedEvent,
                            folders: appState.folders,
                            controller: controller
                        )
                        .frame(width: rem(MeetingsListLogic.detailPaneWidth))
                    }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if actionPanelOpen {
                    actionPanelOverlay(context)
                }
            }
            .muesliKeyMonitor(isActive: true, editorShortcuts: [MeetingsBottomEdge.askShortcut]) { command, focus in
                handleKey(command, focus: focus, context: context)
            }
            .onChange(of: order) { previous, current in
                listSelection = MuesliListSelection.reconciled(selection, previousOrder: previous, newOrder: current)
            }
            .onChange(of: barContent(context), initial: true) { _, content in
                chrome.bar = content
            }
            .onChange(of: chrome.primaryRequest) { _, _ in
                if let selection = context.selection { runPrimary(selection, context: context) }
            }
            .onChange(of: chrome.actionsRequest) { _, _ in
                toggleActionPanel()
            }
        }
        .onChange(of: titleQuery) { _, _ in
            listSelection = nil
            scrollTarget = order.first
        }
        .onAppear {
            if let id = appState.selectedMeetingID, order.contains(.meeting(id)) {
                listSelection = .meeting(id)
                scrollTarget = .meeting(id)
            }
            titleQueryFocused = true
            switch openPanelOnAppear {
            case .actions: openActionPanel()
            case .chat: toggleChatPanel()
            case .none: break
            }
        }
        .onDisappear {
            chrome.chatPanelOpen = false
        }
        .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
            localeChangeVersion &+= 1
        }
        .onDrop(of: ["public.file-url"], isTargeted: nil) { providers in
            guard let provider = providers.first else { return false }
            let folderID = appState.selectedFolderID
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, _ in
                guard let data = item as? Data,
                      let urlString = String(data: data, encoding: .utf8),
                      let url = URL(string: urlString) else { return }
                guard AudioFileImportController.isSupportedFileURL(url) else { return }
                DispatchQueue.main.async {
                    controller.importAudioFileFromURL(url, folderID: folderID)
                }
            }
            return true
        }
        .alert("Rename meeting", isPresented: Binding(get: { renameTarget != nil }, set: { if !$0 { renameTarget = nil } })) {
            TextField("Meeting title", text: $renameText)
            Button("Rename") {
                let title = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
                if let meeting = renameTarget, !title.isEmpty, title != meeting.title {
                    controller.updateMeetingTitle(id: meeting.id, title: title)
                    showToast("Renamed to \(title)")
                }
                renameTarget = nil
            }
            Button("Cancel", role: .cancel) { renameTarget = nil }
        }
        .alert("Delete Meeting", isPresented: Binding(get: { deleteTarget != nil }, set: { if !$0 { deleteTarget = nil } })) {
            Button("Delete", role: .destructive) {
                if let meeting = deleteTarget {
                    controller.deleteMeeting(id: meeting.id)
                    showToast("Deleted \(meeting.title)")
                }
                deleteTarget = nil
            }
            Button("Cancel", role: .cancel) { deleteTarget = nil }
        } message: {
            Text("Are you sure you want to delete this meeting? Saved notes, transcript, and any retained recording will be removed.")
        }
        .alert("New Folder", isPresented: Binding(get: { newFolderTarget != nil }, set: { if !$0 { newFolderTarget = nil } })) {
            TextField("Folder name", text: $newFolderName)
            Button("Create") {
                let name = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
                if let meeting = newFolderTarget, !name.isEmpty {
                    controller.createFolderAndMoveMeeting(name: name, meetingID: meeting.id)
                    showToast("Moved to \(name)")
                }
                newFolderTarget = nil
            }
            Button("Cancel", role: .cancel) { newFolderTarget = nil }
        } message: {
            Text("Create a new folder and move this meeting into it.")
        }
    }

    /// The band covers the day across every folder, so it shows on the whole library and steps
    /// aside while a search narrows the list.
    private var showsToday: Bool {
        appState.selectedFolderID == nil
            && titleQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // MARK: - 2. SEARCH ROW

    /// The top of the page: the search field filters the list and the scope menu beside it picks
    /// the whole library, a folder, a source or the People directory.
    private var searchRow: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            TextField("", text: $titleQuery)
                .textFieldStyle(.plain)
                .focused($titleQueryFocused)
                .muesliField(searchPlaceholder, value: titleQuery, isFocused: titleQueryFocused,
                             leadingSymbol: "magnifyingglass", font: MuesliTheme.font(size: 15))
                .accessibilityIdentifier("meetings.titleFilter")
            scopeMenu
            DashboardICloudSyncButton(
                isEnabled: appState.config.iCloudSyncEnabled,
                isSyncing: appState.isICloudSyncInProgress,
                hasError: appState.iCloudBridgeState == .error,
                onSync: { controller.performICloudSync() },
                onSetUp: {
                    appState.selectedSettingsPane = .general
                    controller.openSettingsTab()
                }
            )
        }
        .padding(.horizontal, rem(16))
        .padding(.vertical, rem(10))
    }

    private var searchPlaceholder: String {
        appState.selectedFolderID == nil ? "Search meetings…" : "Search \(currentScopeName)…"
    }

    private var scopeMenu: some View {
        Menu {
            Button {
                controller.showMeetingsHome(folderID: nil)
            } label: {
                Label("All meetings", systemImage: appState.selectedFolderID == nil ? "checkmark" : "tray.full")
            }
            if !appState.folders.isEmpty {
                Divider()
                ForEach(appState.folders) { folder in
                    Button {
                        controller.showMeetingsHome(folderID: folder.id)
                    } label: {
                        Label(MeetingsListLogic.folderPath(folder.id, folders: appState.folders) ?? folder.name,
                              systemImage: appState.selectedFolderID == folder.id ? "checkmark" : "folder")
                    }
                }
            }
            if appState.showsDeviceOriginFilter {
                Divider()
                ForEach(RecordOriginFilter.allCases, id: \.self) { origin in
                    Button {
                        controller.filterMeetings(origin: origin)
                    } label: {
                        Label(origin == .all ? "All sources" : origin.label,
                              systemImage: appState.meetingOriginFilter == origin ? "checkmark" : "iphone.and.arrow.forward")
                    }
                }
            }
            Divider()
            Button {
                chrome.showsPeople = true
            } label: {
                Label("People", systemImage: "person.2")
            }
        } label: {
            HStack(spacing: rem(6)) {
                MuesliTheme.menuLabelSymbol(appState.selectedFolderID == nil ? "tray.full" : "folder")
                    .font(.system(size: rem(11)))
                Text(appState.selectedFolderID == nil ? "All meetings" : currentScopeName)
                    .font(MuesliTheme.font(size: 13, weight: .medium))
                    .lineLimit(1)
                MuesliTheme.menuLabelSymbol("chevron.up.chevron.down")
                    .font(.system(size: rem(9), weight: .semibold))
            }
            .foregroundStyle(MuesliTheme.textPrimary)
            .padding(.horizontal, rem(10))
            .frame(minHeight: rem(28))
            .background(MuesliTheme.surfacePrimary, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Choose which meetings to show")
        .accessibilityLabel("Meetings scope")
    }

    // MARK: - 3. LIST

    private func listScroll(
        presentation: MeetingBrowserPresentation,
        groups: [MeetingDayGroup],
        today: TodayOverview?,
        context: ListContext
    ) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    if appState.isMeetingStarting {
                        MeetingPreparationBanner(
                            status: appState.meetingStartStatus,
                            onCancel: { controller.cancelMeetingPreparation() }
                        )
                        .padding(.top, rem(8))
                    }

                    if today != nil {
                        todayBand(context: context)
                            .id("today-band")
                    }

                    if presentation.meetings.isEmpty {
                        emptyState
                    } else {
                        ForEach(groups) { group in
                            MuesliListSectionHeader(title: group.header.uppercased())
                                .id("\(group.id)-\(localeChangeVersion)")
                            ForEach(group.meetings) { meeting in
                                meetingRow(meeting, context: context)
                                    .id(MeetingsListItemID.meeting(meeting.id))
                            }
                        }
                    }
                }
                .padding(.horizontal, rem(8))
                .padding(.bottom, rem(12))
            }
            .onChange(of: scrollTarget) { _, target in
                guard let target else { return }
                if case .today = target {
                    proxy.scrollTo("today-band")
                } else {
                    proxy.scrollTo(target)
                }
            }
        }
    }

    /// The band redraws on its own minute schedule so its countdowns and the day line stay
    /// current without rebuilding the list below it.
    private func todayBand(context: ListContext) -> some View {
        SwiftUI.TimelineView(.everyMinute) { timeline in
            let now = fixedNow ?? timeline.date
            let overview = TodayOverviewLogic.overview(
                meetings: scopedMeetings,
                upcoming: appState.visibleUpcomingCalendarEvents,
                now: now,
                calendar: .current
            )
            let selectedCard: TodayCardID? = {
                if case .today(let id) = context.selection { return id }
                return nil
            }()
            TodayOverviewBand(
                overview: overview,
                now: now,
                selection: selectedCard,
                isRecordingActive: appState.isMeetingRecording,
                primaryLabel: { card in
                    card.event.flatMap { primaryAction(for: .today(card.id), meeting: nil, event: $0)?.label }
                },
                onSelect: { id in select(.today(id), context: context) },
                onActivate: { id in runPrimary(.today(id), context: context) },
                onStop: { controller.stopMeetingRecording() }
            )
        }
    }

    private func meetingRow(_ meeting: MeetingRecord, context: ListContext) -> some View {
        let id = MeetingsListItemID.meeting(meeting.id)
        let folder = MeetingsListLogic.folderPath(of: meeting, folders: appState.folders, browsedFolderID: appState.selectedFolderID)
        return MuesliListRow(
            icon: MeetingsListLogic.icon(for: meeting),
            title: meeting.title,
            accessories: MeetingsListLogic.accessories(for: meeting, folderName: folder),
            isSelected: context.selection == id,
            accessibilityHint: "Open meeting",
            onSelect: { select(id, context: context) },
            onActivate: { runPrimary(id, context: context) }
        )
    }

    /// A click selects while the detail pane is there to show it; in a narrow window, where the
    /// selection shows nothing more, a click opens the meeting as before.
    private func select(_ id: MeetingsListItemID, context: ListContext) {
        listSelection = id
        if !context.showsPane, id.meetingID != nil {
            runPrimary(id, context: context)
        }
    }

    // MARK: - 4. ACTIONS

    private func primaryAction(
        for id: MeetingsListItemID,
        meeting: MeetingRecord?,
        event: UnifiedCalendarEvent?
    ) -> (label: String, perform: () -> Void)? {
        if let meetingID = id.meetingID {
            let isLive = meeting?.status == .recording
            return (isLive ? "Open notes" : "Open meeting", { controller.showMeetingDocument(id: meetingID) })
        }
        guard let event else { return nil }
        if let meetingURL = event.meetingURL, !appState.isMeetingRecording, !appState.isMeetingStarting {
            let armed = appState.config.meetingJoinDefaultAction.resolved(hasJoinAndRecord: true, hasJoinOnly: true)
            return (armed.buttonLabel, { performJoinAction(armed, for: event, meetingURL: meetingURL) })
        }
        return ("Add to meetings", {
            controller.createMeetingFromCalendarEvent(event, folderID: nil)
        })
    }

    private func runPrimary(_ id: MeetingsListItemID, context: ListContext) {
        listSelection = id
        let meeting = id.meetingID.flatMap { meetingID in scopedMeetings.first { $0.id == meetingID } }
        let event = id.eventID.flatMap { eventID in appState.visibleUpcomingCalendarEvents.first { $0.id == eventID } }
        primaryAction(for: id, meeting: meeting, event: event)?.perform()
    }

    private func actionSections(_ context: ListContext) -> [MuesliActionSection] {
        var sections: [MuesliActionSection] = []
        if let meeting = context.selectedMeeting {
            sections.append(MuesliActionSection(id: "meeting", title: "Meeting", actions: meetingActions(meeting)))
        } else if let event = context.selectedEvent {
            sections.append(MuesliActionSection(id: "event", title: "Calendar event", actions: eventActions(event)))
        }
        sections.append(MuesliActionSection(id: "screen", title: "Meetings", actions: screenActions()))
        return sections
    }

    private func meetingActions(_ meeting: MeetingRecord) -> [MuesliAction] {
        let isLive = meeting.status == .recording
        var actions = [
            MuesliAction(id: "open", title: isLive ? "Open notes" : "Open meeting", symbol: "arrow.up.right.square",
                         shortcut: .returnKey) { controller.showMeetingDocument(id: meeting.id) },
        ]
        if isLive {
            let paused = appState.isMeetingRecordingPaused
            actions.append(MuesliAction(id: "pause", title: paused ? "Resume recording" : "Pause recording",
                                        symbol: paused ? "play.fill" : "pause.fill",
                                        isEnabled: appState.isMeetingRecording) { controller.toggleMeetingRecordingPause() })
            actions.append(MuesliAction(id: "stop", title: "Stop recording", symbol: "stop.fill",
                                        shortcut: MeetingsBottomEdge.stopShortcut, isEnabled: appState.isMeetingRecording,
                                        shortcutIsMenuOwned: true) { controller.stopMeetingRecording() })
        }
        actions.append(MuesliAction(id: "rename", title: "Rename…", symbol: "pencil",
                                    shortcut: MeetingsBottomEdge.renameShortcut) {
            renameText = meeting.title
            renameTarget = meeting
        })
        actions.append(MuesliAction(id: "move", title: "Move to folder…", symbol: "folder",
                                    shortcut: MeetingsBottomEdge.moveShortcut,
                                    children: folderSections(selected: meeting.folderID) { folderID, name in
            controller.moveMeeting(id: meeting.id, toFolder: folderID)
            showToast(folderID == nil ? "Moved to Unfiled" : "Moved to \(name)")
        } onCreate: {
            newFolderName = ""
            newFolderTarget = meeting
        }))
        actions.append(MuesliAction(id: "delete", title: "Delete meeting…", symbol: "trash",
                                    shortcut: MeetingsBottomEdge.deleteShortcut, role: .destructive,
                                    isEnabled: controller.canDeleteMeeting(meeting)) { deleteTarget = meeting })
        return actions
    }

    private func eventActions(_ event: UnifiedCalendarEvent) -> [MuesliAction] {
        var actions: [MuesliAction] = []
        if let meetingURL = event.meetingURL, !appState.isMeetingRecording, !appState.isMeetingStarting {
            let configured = appState.config.meetingJoinDefaultAction
            let armed = configured.resolved(hasJoinAndRecord: true, hasJoinOnly: true)
            actions.append(MuesliAction(id: "join-armed", title: armed.buttonLabel, symbol: armed.symbolName,
                                        shortcut: .returnKey) { performJoinAction(armed, for: event, meetingURL: meetingURL) })
            for alternative in configured.availableAlternatives(hasJoinAndRecord: true, hasJoinOnly: true) {
                actions.append(MuesliAction(id: "join-\(alternative.buttonLabel)", title: alternative.buttonLabel,
                                            symbol: alternative.symbolName) {
                    performJoinAction(alternative, for: event, meetingURL: meetingURL)
                })
            }
        }
        actions.append(MuesliAction(id: "add", title: "Add to meetings", symbol: "plus.square",
                                    shortcut: event.meetingURL == nil ? .returnKey : nil) {
            controller.createMeetingFromCalendarEvent(event, folderID: nil)
            showToast("Added \(event.title)")
        })
        if !appState.folders.isEmpty {
            actions.append(MuesliAction(id: "add-folder", title: "Add to folder…", symbol: "folder.badge.plus",
                                        shortcut: MeetingsBottomEdge.moveShortcut,
                                        children: folderSections(selected: nil, includesUnfiled: false) { folderID, name in
                controller.createMeetingFromCalendarEvent(event, folderID: folderID)
                showToast("Added to \(name)")
            }))
        }
        actions.append(MuesliAction(id: "hide", title: "Hide from Today", symbol: "eye.slash") {
            MuesliMotion.perform(.easeOut(duration: 0.2)) { controller.hideCalendarEvent(event) }
        })
        return actions
    }

    private func screenActions() -> [MuesliAction] {
        let busy = appState.isMeetingRecording || appState.isMeetingStarting
        var actions = [
            MuesliAction(id: "new", title: "New meeting", symbol: "person.wave.2",
                         shortcut: MeetingsBottomEdge.newMeetingShortcut, isEnabled: !busy) {
                controller.startQuickNoteMeeting(folderID: appState.selectedFolderID)
            },
            MuesliAction(id: "ask", title: "Ask about meetings", symbol: "bubble.left.and.text.bubble.right",
                         shortcut: MeetingsBottomEdge.askShortcut) { toggleChatPanel() },
            MuesliAction(id: "import-audio", title: "Import audio file…", symbol: "square.and.arrow.down",
                         isEnabled: !busy) { controller.importAudioFile(folderID: appState.selectedFolderID) },
            MuesliAction(id: "import-granola", title: "Import from Granola…", symbol: "tray.and.arrow.down",
                         isEnabled: !busy) {
                NewFeatureDiscovery.shared.markUsed(.granolaImport)
                isGranolaImportPresented = true
            },
            MuesliAction(id: "templates", title: "Meeting templates…", symbol: "square.and.pencil") {
                controller.showMeetingTemplatesManager()
            },
            MuesliAction(id: "sort", title: "Sort order", symbol: "arrow.up.arrow.down", children: [
                MuesliActionSection(id: "sort-options", actions: [MeetingBrowserSort.newestFirst, .oldestFirst].map { option in
                    MuesliAction(id: "sort-\(option.label)", title: option.label,
                                 symbol: selectedSort == option ? "checkmark" : "circle") { selectedSort = option }
                }),
            ]),
            MuesliAction(id: "range", title: "Date range", symbol: "line.3.horizontal.decrease", children: [
                MuesliActionSection(id: "range-options", actions: availableFilters.map { filter in
                    MuesliAction(id: "range-\(filter.label)", title: filter.label,
                                 symbol: selectedFilter == filter ? "checkmark" : "calendar") { selectedFilter = filter }
                }),
            ]),
            MuesliAction(id: "people", title: "Show people", symbol: "person.2") { chrome.showsPeople = true },
        ]
        if emptyStateHasFilters {
            actions.append(MuesliAction(id: "clear", title: "Clear filters", symbol: "xmark.circle") { clearMeetingFilters() })
        }
        return actions
    }

    /// The folder page of a move: Unfiled, every folder by its path, and a new folder.
    private func folderSections(
        selected: Int64?,
        includesUnfiled: Bool = true,
        onPick: @escaping (Int64?, String) -> Void,
        onCreate: (() -> Void)? = nil
    ) -> [MuesliActionSection] {
        var folders: [MuesliAction] = []
        if includesUnfiled {
            folders.append(MuesliAction(id: "folder-none", title: "Unfiled", symbol: selected == nil ? "checkmark" : "tray") {
                onPick(nil, "Unfiled")
            })
        }
        for folder in appState.folders {
            let path = MeetingsListLogic.folderPath(folder.id, folders: appState.folders) ?? folder.name
            folders.append(MuesliAction(id: "folder-\(folder.id)", title: path,
                                        symbol: selected == folder.id ? "checkmark" : "folder") { onPick(folder.id, folder.name) })
        }
        var sections = [MuesliActionSection(id: "folders", actions: folders)]
        if let onCreate {
            sections.append(MuesliActionSection(id: "folder-create", actions: [
                MuesliAction(id: "folder-new", title: "New folder…", symbol: "folder.badge.plus", perform: onCreate),
            ]))
        }
        return sections
    }

    // MARK: - 5. ACTION PANEL AND BAR

    private func currentPanelSections(_ context: ListContext) -> [MuesliActionSection] {
        actionPages.last?.sections ?? actionSections(context)
    }

    private func visiblePanelSections(_ context: ListContext) -> [MuesliActionSection] {
        MuesliActionPanelLogic.filtered(currentPanelSections(context), query: actionQuery)
    }

    private func actionPanelOverlay(_ context: ListContext) -> some View {
        let sections = visiblePanelSections(context)
        let selected = actionSelection.flatMap { id in
            MuesliActionPanelLogic.flattened(sections).contains { $0.id == id && $0.isEnabled } ? id : nil
        } ?? MuesliActionPanelLogic.firstEnabledID(in: sections)
        return ZStack(alignment: .bottomTrailing) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { closeActionPanel() }
                .accessibilityHidden(true)
            MuesliActionPanel(
                pageTitle: actionPages.last?.title,
                sections: sections,
                selectedID: selected,
                query: $actionQuery,
                onRun: { run($0) }
            )
            .padding(.trailing, rem(8))
            .padding(.bottom, rem(6))
        }
        .onChange(of: actionQuery) { _, _ in actionSelection = nil }
    }

    private func barContent(_ context: ListContext) -> MeetingsActionBarContent {
        MeetingsActionBarContent(
            title: currentScopeName,
            detail: barDetail(meetingCount: context.meetingCount),
            toast: toast,
            primaryLabel: context.selection.flatMap {
                primaryAction(for: $0, meeting: context.selectedMeeting, event: context.selectedEvent)?.label
            }
        )
    }

    private func barDetail(meetingCount: Int) -> String {
        var parts = ["\(meetingCount) meeting\(meetingCount == 1 ? "" : "s")"]
        if selectedFilter != .all { parts.append(selectedFilter.label) }
        if selectedSort != .newestFirst { parts.append(selectedSort.label) }
        if appState.meetingOriginFilter != .all { parts.append(appState.meetingOriginFilter.label) }
        return parts.joined(separator: " · ")
    }

    private func run(_ action: MuesliAction) {
        guard action.isEnabled else { return }
        if let children = action.children {
            actionPages.append(ActionPage(title: action.title.replacingOccurrences(of: "…", with: ""), sections: children))
            actionQuery = ""
            actionSelection = nil
            actionPanelOpen = true
            return
        }
        closeActionPanel()
        action.perform()
    }

    private func toggleActionPanel() {
        if actionPanelOpen { closeActionPanel() } else { openActionPanel() }
    }

    private func openActionPanel() {
        actionPages = []
        actionQuery = ""
        actionSelection = nil
        chrome.chatPanelOpen = false
        actionPanelOpen = true
    }

    private func closeActionPanel() {
        actionPanelOpen = false
        actionPages = []
        actionQuery = ""
        actionSelection = nil
        titleQueryFocused = true
    }

    private func toggleChatPanel() {
        actionPanelOpen = false
        chrome.toggleChatPanel()
        // The composer takes the caret as it opens; the search field takes it back on close.
        titleQueryFocused = !chrome.chatPanelOpen
    }

    private func showToast(_ text: String) {
        toast = text
        toastGeneration &+= 1
        let generation = toastGeneration
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if toastGeneration == generation { toast = nil }
        }
    }

    // MARK: - 6. KEYBOARD

    private func handleKey(_ command: MuesliListCommand, focus: MuesliKeyRouting.Focus, context: ListContext) -> Bool {
        if actionPanelOpen { return handlePanelKey(command, context: context) }
        switch command {
        case .moveUp, .moveDown:
            guard !context.order.isEmpty else { return false }
            let next = MuesliListSelection.moved(context.selection, in: context.order, by: command == .moveUp ? -1 : 1)
            listSelection = next
            scrollTarget = next
            return true
        case .activate:
            guard let selection = context.selection else { return false }
            runPrimary(selection, context: context)
            return true
        case .escape:
            if chrome.chatPanelOpen { chrome.chatPanelOpen = false; titleQueryFocused = true; return true }
            if !titleQuery.isEmpty { titleQuery = ""; return true }
            return false
        case .shortcut(let shortcut):
            if shortcut == MeetingsBottomEdge.askShortcut { toggleChatPanel(); return true }
            if focus == .multiLineEditor { return false }
            if shortcut == MeetingsBottomEdge.actionsShortcut { toggleActionPanel(); return true }
            guard let action = MuesliActionPanelLogic.action(for: shortcut, in: actionSections(context)) else { return false }
            run(action)
            return true
        }
    }

    private func handlePanelKey(_ command: MuesliListCommand, context: ListContext) -> Bool {
        let sections = visiblePanelSections(context)
        let current = actionSelection ?? MuesliActionPanelLogic.firstEnabledID(in: sections)
        switch command {
        case .moveUp, .moveDown:
            actionSelection = MuesliActionPanelLogic.moved(current, in: sections, by: command == .moveUp ? -1 : 1)
            return true
        case .activate:
            if let action = MuesliActionPanelLogic.flattened(sections).first(where: { $0.id == current }) { run(action) }
            return true
        case .escape:
            if actionPages.isEmpty {
                closeActionPanel()
            } else {
                actionPages.removeLast()
                actionQuery = ""
                actionSelection = nil
            }
            return true
        case .shortcut(let shortcut):
            if shortcut == MeetingsBottomEdge.actionsShortcut { closeActionPanel(); return true }
            if shortcut == MeetingsBottomEdge.askShortcut { toggleChatPanel(); return true }
            guard let action = MuesliActionPanelLogic.action(for: shortcut, in: currentPanelSections(context)) else { return false }
            run(action)
            return true
        }
    }

    // MARK: - 7. JOIN

    private func performJoinAction(
        _ action: MeetingJoinDefaultAction,
        for event: UnifiedCalendarEvent,
        meetingURL: URL
    ) {
        // Both transcribe actions must carry calendar occurrence identity: it is
        // what keeps the calendar title (MeetingSession.calendarTitleCandidate)
        // and what createMeetingFromCalendarEvent dedupes against. Without it
        // the same event can end up as two meetings.
        switch action {
        case .joinAndRecord:
            controller.joinAndRecord(
                title: event.title,
                meetingURL: meetingURL,
                endDate: event.endDate,
                calendarOccurrence: event.resolvedCalendarOccurrence
            )
        case .joinOnly:
            controller.joinOnly(meetingURL: meetingURL, endDate: event.endDate)
        case .recordOnly:
            controller.recordOnly(
                title: event.title,
                meetingURL: meetingURL,
                endDate: event.endDate,
                calendarOccurrence: event.resolvedCalendarOccurrence
            )
        }
    }

    // MARK: - 8. EMPTY STATE

    private var availableFilters: [MeetingBrowserFilter] {
        MeetingBrowserLogic.availableFilters(for: scopedMeetings)
    }

    private var emptyState: some View {
        MuesliEmptyState(
            symbol: appState.selectedFolderID == nil ? "person.2.wave.2" : "folder",
            title: emptyStateTitle,
            detail: emptyStateInstruction
        ) {
            emptyStateActions
        }
        .padding(.vertical, MuesliTheme.spacing32)
        .frame(maxWidth: .infinity)
    }

    // Filters that hide every meeting make the empty state an undo, not a dead end.
    private var emptyStateHasFilters: Bool {
        !titleQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || appState.meetingOriginFilter != .all
            || selectedFilter != .all
    }

    private var emptyStateActions: some View {
        HStack(spacing: MuesliTheme.spacing8) {
            if MeetingBrowserLogic.emptyStateActions(hasFilters: emptyStateHasFilters).contains(.clearFilters) {
                Button { clearMeetingFilters() } label: {
                    emptyStateActionLabel("Clear filters")
                }
                .buttonStyle(.muesli(.secondary))
            } else {
                Button {
                    controller.startQuickNoteMeeting(folderID: appState.selectedFolderID)
                } label: {
                    emptyStateActionLabel("New meeting")
                }
                .buttonStyle(.muesli(.secondary))
                .disabled(appState.isMeetingRecording || appState.isMeetingStarting)

                Button {
                    controller.importAudioFile(folderID: appState.selectedFolderID)
                } label: {
                    emptyStateActionLabel("Import audio")
                }
                .buttonStyle(.muesli(.secondary))
            }
        }
    }

    private func emptyStateActionLabel(_ title: String) -> some View {
        Text(title)
            .font(MuesliTheme.font(size: 12, weight: .semibold))
            .padding(.horizontal, MuesliTheme.spacing12)
            .frame(minHeight: rem(28))
    }

    private func clearMeetingFilters() {
        selectedFilter = .all
        titleQuery = ""
        controller.filterMeetings(origin: .all)
    }

    private var emptyStateTitle: String {
        switch appState.meetingOriginFilter {
        case .thisMac:
            return "No meetings from this Mac"
        case .fromIPhone:
            return "No meetings from iPhone"
        case .all:
            return appState.selectedFolderID == nil ? "No meetings yet" : "No meetings in this folder"
        }
    }

    private var emptyStateInstruction: String {
        if !titleQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Try another title, source, time range, or folder."
        }
        if emptyStateHasFilters {
            return "Try another source, time range, or folder."
        }
        return appState.selectedFolderID == nil
            ? "Start a new meeting with Command-N or import a recording to create your first meeting note."
            : "Choose another folder or move a meeting here with Move to folder in Actions."
    }
}


/// The meeting directory uses the same bounded indexed queries as global search.
private struct MeetingPeopleDirectory: View {
    let controller: MuesliController
    @State private var query = ""
    @State private var people: [MeetingParticipantDraft] = []
    @State private var selected: MeetingParticipantDraft?
    @State private var meetings: [GlobalSearchResult] = []
    @State private var moreMeetings = false
    @State private var displayedMeetingsRevision: [Int64]?
    @State private var meetingPageGeneration = UUID()
    @State private var duplicates: [DuplicateMeetingPeople] = []
    @State private var history: [MeetingPeopleMerge] = []
    @State private var candidate: DuplicateMeetingPeople?
    @State private var peopleError: String?
    @State private var meetingsError: String?
    @State private var reviewError: String?
    @State private var actionError: String?
    @State private var busy = false
    @State private var revision = 0
    @FocusState private var peopleQueryFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: rem(16)) {
            if let selected {
                Button { self.selected = nil; meetings = [] } label: {
                    Label("People", systemImage: "chevron.left")
                }.buttonStyle(.muesli(.quiet))
                Text(selected.displayName).font(MuesliTheme.title2())
                if let email = selected.emailAddress { Text(email).foregroundStyle(MuesliTheme.textSecondary) }
                if meetings.isEmpty { Text("No meetings found.").foregroundStyle(MuesliTheme.textSecondary) }
                ForEach(meetings) { meeting in
                    Button {
                        if let id = Int64(meeting.sourceID) { controller.showMeetingDocument(id: id) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: rem(4)) {
                                Text(meeting.title).font(MuesliTheme.headline())
                                Text(meeting.date.formatted(date: .abbreviated, time: .shortened))
                                    .font(MuesliTheme.caption()).foregroundStyle(MuesliTheme.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(MuesliTheme.textSecondary)
                        }.padding(.horizontal, rem(12)).frame(minHeight: rem(28)).contentShape(Rectangle())
                    }.buttonStyle(.muesli(.quiet))
                }
                if moreMeetings {
                    Button("Show more meetings") { Task { await loadMeetings(selected, append: true) } }
                        .buttonStyle(.muesli(.quiet)).disabled(busy)
                }
            } else {
                TextField("", text: $query)
                    .textFieldStyle(.plain)
                    .focused($peopleQueryFocused)
                    .muesliField("Search people…", value: query, isFocused: peopleQueryFocused,
                                  leadingSymbol: "magnifyingglass", accessibilityLabel: "Search people")
                if !duplicates.isEmpty {
                    VStack(alignment: .leading, spacing: rem(8)) {
                        Label("Possible duplicates", systemImage: "person.2.fill")
                            .font(MuesliTheme.headline())
                            .foregroundStyle(MuesliTheme.warningText)
                        if duplicates.count == 100 {
                            Text("Showing the first 100 pairs.").font(MuesliTheme.caption()).foregroundStyle(MuesliTheme.textSecondary)
                        }
                        ForEach(duplicates) { pair in
                            HStack {
                                VStack(alignment: .leading, spacing: rem(4)) {
                                    Text("\(pair.first.displayName) · \(pair.second.displayName)")
                                    Text(pair.evidence.hasPrefix("contact:") ? "Same contact" : "Same email: \(pair.evidence)")
                                        .font(MuesliTheme.caption()).foregroundStyle(MuesliTheme.warningText)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .fixedSize(horizontal: false, vertical: true)
                                Button { candidate = pair } label: {
                                    Text("Review")
                                        .font(MuesliTheme.callout())
                                        .padding(.horizontal, rem(12))
                                        .padding(.vertical, rem(8))
                                }
                                .buttonStyle(.muesli(.secondary))
                                .fixedSize()
                                .disabled(busy)
                            }
                            .padding(rem(16))
                            .background {
                                RoundedRectangle(cornerRadius: rem(10))
                                    .fill(MuesliTheme.backgroundRaised)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: rem(10))
                                            .fill(MuesliTheme.warningText.opacity(MuesliTheme.opacitySubtle))
                                    }
                            }
                            .overlay {
                                RoundedRectangle(cornerRadius: rem(10))
                                    .strokeBorder(MuesliTheme.warningText.opacity(MuesliTheme.opacityMedium), lineWidth: 1)
                                    .allowsHitTesting(false)
                            }
                        }
                    }
                }
                if !history.isEmpty {
                    DisclosureGroup("Merged people") {
                        ForEach(history) { merge in
                            HStack {
                                Text("\(merge.sourceName) → \(merge.targetName)")
                                Spacer()
                                Button("Undo") { Task { await undo(merge) } }.disabled(busy)
                            }.padding(.vertical, rem(4))
                        }
                    }
                }
                if people.isEmpty {
                    Text("No people found.").foregroundStyle(MuesliTheme.textSecondary)
                } else {
                    if people.count == 100 {
                        Text("Showing the first 100 people. Search to narrow the list.").font(MuesliTheme.caption()).foregroundStyle(MuesliTheme.textSecondary)
                    }
                    LazyVStack(spacing: 0) {
                        ForEach(people, id: \.participantIdentifier) { person in
                            Button { selected = person } label: {
                                HStack {
                                    PeopleMonogram(name: person.displayName)
                                    VStack(alignment: .leading, spacing: rem(4)) {
                                        Text(person.displayName).font(MuesliTheme.headline())
                                        if let email = person.emailAddress {
                                            Text(email).font(MuesliTheme.caption()).foregroundStyle(MuesliTheme.textSecondary)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundStyle(MuesliTheme.textSecondary)
                                }.padding(.horizontal, rem(12)).frame(minHeight: rem(28)).contentShape(Rectangle())
                            }.buttonStyle(.muesli(.quiet))
                        }
                    }
                }
            }
            Group {
                if let peopleError { PeopleErrorLine(message: peopleError) }
                if let meetingsError { PeopleErrorLine(message: meetingsError) }
                if let reviewError { PeopleErrorLine(message: reviewError) }
                if let actionError { PeopleErrorLine(message: actionError) }
            }
        }
        .task(id: "\(query)|\(revision)") {
            do {
                try await Task.sleep(for: .milliseconds(200))
                let result = try await controller.globalSearchWorker.people(matching: query)
                guard !Task.isCancelled else { return }
                people = result
                peopleError = nil
            } catch is CancellationError {} catch {
                guard !Task.isCancelled else { return }
                peopleError = "People couldn’t load. Try again."
            }
        }
        .task(id: selected?.personID) {
            meetingPageGeneration = UUID()
            meetings = []; moreMeetings = false; displayedMeetingsRevision = nil; meetingsError = nil
            if let selected { await loadMeetings(selected, append: false) }
        }
        .task(id: revision) { await refreshReview() }
        .onReceive(NotificationCenter.default.publisher(for: .meetingParticipantsDidChange)) { _ in revision += 1 }
        .confirmationDialog("Merge these people?", isPresented: Binding(get: { candidate != nil }, set: { if !$0 { candidate = nil } }), titleVisibility: .visible, presenting: candidate) { pair in
            Button("Merge as \(pair.first.displayName)") { Task { await merge(pair, keep: pair.first) } }
            Button("Merge as \(pair.second.displayName)") { Task { await merge(pair, keep: pair.second) } }
            Button("Cancel", role: .cancel) { candidate = nil }
        } message: { pair in
            Text("Choose a name for the merged person. Their meetings and email addresses will be combined. You can undo this from Merged people.")
        }
    }

    private func refreshReview() async {
        do {
            duplicates = try await controller.globalSearchWorker.duplicatePeople()
            history = try await controller.globalSearchWorker.peopleMergeHistory()
            guard !Task.isCancelled else { return }
            reviewError = nil
        } catch is CancellationError {} catch {
            guard !Task.isCancelled else { return }
            reviewError = "Duplicate review couldn’t load."
        }
    }

    private func merge(_ pair: DuplicateMeetingPeople, keep: MeetingParticipantDraft) async {
        guard let target = keep.personID else { return }
        let other = pair.first.personID == target ? pair.second.personID : pair.first.personID
        guard let other else { return }
        busy = true; defer { busy = false }
        do {
            try await controller.globalSearchWorker.mergePeople(targetID: target, sourceID: other)
            candidate = nil; actionError = nil; revision += 1
        } catch { actionError = error.localizedDescription; revision += 1 }
    }

    private func undo(_ merge: MeetingPeopleMerge) async {
        busy = true; defer { busy = false }
        do {
            try await controller.globalSearchWorker.undoPeopleMerge(id: merge.id)
            actionError = nil; revision += 1
        } catch { actionError = error.localizedDescription }
    }

    private func loadMeetings(_ person: MeetingParticipantDraft, append: Bool) async {
        guard !append || !busy else { return }
        if !append { meetingPageGeneration = UUID() }
        let generation = meetingPageGeneration
        if append { busy = true }
        defer { if append { busy = false } }
        do {
            var token = try await controller.globalSearchWorker.changeToken()
            guard !Task.isCancelled, meetingPageGeneration == generation, selected?.participantIdentifier == person.participantIdentifier else { return }
            if append, displayedMeetingsRevision != token {
                await loadMeetings(person, append: false)
                return
            }
            var request = GlobalSearchQuery(text: "", kinds: [.meeting], person: person, limit: 101)
            if append { request.offset = meetings.count }
            var found = try await controller.globalSearchWorker.search(request)
            guard !Task.isCancelled, meetingPageGeneration == generation, selected?.participantIdentifier == person.participantIdentifier else { return }
            var latest = try await controller.globalSearchWorker.changeToken()
            guard !Task.isCancelled, meetingPageGeneration == generation, selected?.participantIdentifier == person.participantIdentifier else { return }
            if !append && latest != token {
                token = latest
                found = try await controller.globalSearchWorker.search(request)
                latest = try await controller.globalSearchWorker.changeToken()
                guard !Task.isCancelled, meetingPageGeneration == generation, selected?.participantIdentifier == person.participantIdentifier else { return }
            }
            if latest != token {
                if append { await loadMeetings(person, append: false) }
                else { meetingsError = "Meetings changed. Try again." }
                return
            }
            if append { meetings.append(contentsOf: found.prefix(100)) }
            else { meetings = Array(found.prefix(100)) }
            moreMeetings = found.count > 100
            displayedMeetingsRevision = latest
            meetingsError = nil
        } catch is CancellationError {} catch {
            guard !Task.isCancelled, meetingPageGeneration == generation, selected?.participantIdentifier == person.participantIdentifier else { return }
            meetingsError = "Meetings couldn’t load."
        }
    }
}
