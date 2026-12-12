// ───────────────────────────────────────────────────────────────
// MODULE: Dictations View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import SwiftUI
import MuesliCore

// MARK: - 2. DICTATIONS VIEW
/// Every dictation as a keyboard list: the search field on top, a gray line of figures and
/// filters under it, one line per dictation, and the action bar with Return to copy.
struct DictationsView: View {
    let appState: AppState
    let controller: MuesliController
    /// Shared with the dashboard, which draws the bottom edge of the list.
    var chrome = MeetingsListChrome()
    @Environment(\.meetingsListOpenPanel) private var openPanelOnAppear
    @State private var selectedFilter: HistoryDateFilter = .all
    @State private var search = ""
    @FocusState private var searchFocused: Bool
    @State private var searchRows: [DictationRecord] = []
    @State private var settledSearchKey: String?
    @State private var searchError: String?
    @State private var list = ActivityListModel()

    private var isSearching: Bool { !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// Everything a search answers to, so a filter change or a deletion searches again.
    private var searchKey: String {
        [search, appState.dictationFromDate ?? "", appState.dictationToDate ?? "",
         String(describing: appState.dictationOriginFilter), String(describing: appState.dictationApplicationFilter),
         String(appState.dictationRows.count)].joined(separator: "|")
    }

    private var entries: [TimelineEntry] {
        let records = isSearching ? (settledSearchKey == searchKey ? searchRows : []) : appState.dictationRows
        return records.map(TimelineEntry.dictation)
    }

    /// Everything the keyboard, the action panel and the bar read from one render.
    private struct ListState {
        let entries: [TimelineEntry]
        let groups: [ActivityDayGroup]
        let rows: [String: ActivityRow]
        let order: [String]
        let selection: String?
        let root: [MuesliActionSection]
    }

    private var listState: ListState {
        let entries = entries
        let groups = ActivityListLogic.dayGroups(entries)
        let rows = Dictionary(entries.map { ($0.id, ActivityListLogic.row(for: $0, showsKind: false)) },
                              uniquingKeysWith: { first, _ in first })
        let order = groups.flatMap { $0.entries.map(\.id) }
        let selection = ActivityListLogic.effectiveSelection(list.selection, order: order)
        let selected: (ActivityRow, TimelineEntry)? = selection.flatMap { id in
            guard let entry = entries.first(where: { $0.id == id }), let row = rows[id] else { return nil }
            return (row, entry)
        }
        return ListState(entries: entries, groups: groups, rows: rows, order: order, selection: selection,
                         root: actionSections(selected))
    }

    var body: some View {
        let state = listState
        return focusBehaviors(listBehaviors(content(state), state: state))
            .task { await controller.refreshFailedDictations() }
            .task(id: searchKey) { await runSearch() }
    }

    private func content(_ state: ListState) -> some View {
        VStack(spacing: 0) {
            searchRow
            headerLine
            if !appState.failedDictations.isEmpty {
                FailedDictationsView(appState: appState, controller: controller)
                    .padding(.horizontal, rem(16))
                    .padding(.vertical, MuesliTheme.spacing12)
            }
            if state.entries.isEmpty {
                emptyState
            } else {
                listScroll(groups: state.groups, rows: state.rows, selection: state.selection)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MuesliTheme.backgroundBase)
    }

    private func listBehaviors(_ view: some View, state: ListState) -> some View {
        view
            .overlay(alignment: .bottomTrailing) {
                if list.panel.isOpen {
                    ActivityActionPanelOverlay(model: list, root: state.root)
                }
            }
            .muesliKeyMonitor(isActive: true, editorShortcuts: [ActivityShortcuts.ask]) { command, focus in
                list.handle(command, focus: focus, order: state.order, root: state.root, chrome: chrome, query: $search) { id in
                    runPrimary(id, state: state)
                }
            }
            .onChange(of: state.order) { previous, current in
                list.selection = MuesliListSelection.reconciled(state.selection, previousOrder: previous, newOrder: current)
            }
            .onChange(of: barContent(count: state.entries.count, row: state.selection.flatMap { state.rows[$0] }),
                      initial: true) { _, content in
                chrome.bar = content
            }
            .onChange(of: chrome.primaryRequest) { _, _ in
                if let selection = state.selection { runPrimary(selection, state: state) }
            }
            .onChange(of: chrome.actionsRequest) { _, _ in
                list.togglePanel(chrome: chrome)
            }
            .onChange(of: chrome.secondaryRequest) { _, _ in
                if let action = MuesliActionPanelLogic.action(for: ActivityShortcuts.paste, in: state.root) {
                    list.run(action)
                }
            }
    }

    private func focusBehaviors(_ view: some View) -> some View {
        view
            .onChange(of: list.panel.isOpen) { _, open in
                if !open { searchFocused = true }
            }
            .onChange(of: chrome.chatPanelOpen) { _, open in
                if !open && !list.panel.isOpen { searchFocused = true }
            }
            .onChange(of: search) { _, _ in
                list.selection = nil
            }
            .onAppear {
                searchFocused = true
                switch openPanelOnAppear {
                case .actions: list.togglePanel(chrome: chrome)
                case .chat: chrome.toggleChatPanel()
                case .none: break
                }
            }
            .onDisappear {
                chrome.chatPanelOpen = false
                list.panel.close()
            }
            .activityDeleteConfirmation(model: list, controller: controller)
    }

    private func runSearch() async {
        guard isSearching else { searchRows = []; searchError = nil; settledSearchKey = nil; return }
        let key = searchKey
        do {
            try await Task.sleep(for: .milliseconds(150))
            let found = try await controller.searchDictations(text: search, limit: 200)
            try Task.checkCancellation()
            guard key == searchKey else { return }
            searchRows = found
            searchError = nil
            settledSearchKey = key
        } catch is CancellationError {
        } catch {
            guard !Task.isCancelled, key == searchKey else { return }
            searchRows = []
            searchError = "Search unavailable. Try again."
            settledSearchKey = key
        }
    }

    // MARK: - 3. HEADER

    private var searchRow: some View {
        HStack(spacing: rem(10)) {
            TextField("", text: $search)
                .textFieldStyle(.plain)
                .focused($searchFocused)
                .muesliField("Search dictations…", value: search, isFocused: searchFocused,
                             leadingSymbol: "magnifyingglass", font: MuesliTheme.font(size: 14), chrome: .bare)
                .accessibilityIdentifier("dictations.search")
            if !appState.dictationTargetApplications.isEmpty || appState.dictationApplicationFilter != nil {
                TargetApplicationFilterMenu(
                    applications: appState.dictationTargetApplications,
                    selection: appState.dictationApplicationFilter,
                    onSelect: { controller.filterDictations(application: $0) },
                    asScopeChip: true
                )
            }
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
        .muesliListSearchBar()
    }

    /// The figures on the left as one gray line, the source and date filters on the right.
    private var headerLine: some View {
        HStack(spacing: MuesliTheme.spacing12) {
            ActivityStatsLine(
                stats: ActivityStatsLogic.stats(dictation: appState.filteredDictationStats,
                                                meetings: appState.meetingStats, showsMeetings: false),
                onSelect: { controller.openInsights(section: $0) }
            )
            Spacer(minLength: rem(8))
            if appState.showsDeviceOriginFilter {
                RecordOriginPicker(selection: Binding(
                    get: { appState.dictationOriginFilter },
                    set: { controller.filterDictations(origin: $0) }
                ))
            }
            dateFilterButton
            if appState.config.resolvedOnboardingUseCase.includesVoiceNotes {
                voiceNoteButton
            }
        }
        .padding(.horizontal, rem(16))
        .padding(.vertical, rem(8))
        .frame(minHeight: rem(34))
        .overlay(alignment: .bottom) {
            Rectangle().fill(MuesliTheme.listHairline).frame(height: 1).allowsHitTesting(false)
        }
    }

    private var voiceNoteButton: some View {
        let isRecording = appState.isVoiceNoteRecording
        return Button {
            controller.toggleVoiceNoteRecording()
        } label: {
            HStack(spacing: rem(6)) {
                Image(systemName: isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: rem(11), weight: .semibold))
                Text(isRecording ? "Stop Voice Note" : "Record Voice Note")
                    .font(MuesliTheme.font(size: 12, weight: .semibold))
            }
            .padding(.horizontal, rem(10))
            .frame(height: rem(26))
        }
        .buttonStyle(.muesli(isRecording ? .recording : .primary))
        .disabled(appState.dictationState == .transcribing)
    }

    @ViewBuilder
    private var dateFilterButton: some View {
        Menu {
            ForEach(availableFilters, id: \.self) { filter in
                Button {
                    applyFilter(filter)
                } label: {
                    HStack {
                        Text(filter.label)
                        if selectedFilter == filter {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: rem(4)) {
                MuesliTheme.menuLabelSymbol("line.3.horizontal.decrease")
                    .font(.system(size: rem(11)))
                if selectedFilter != .all {
                    Text(selectedFilter.label)
                        .font(MuesliTheme.font(size: 11))
                }
            }
            .foregroundStyle(selectedFilter != .all ? MuesliTheme.accentText : MuesliTheme.textTertiary)
            .padding(.horizontal, selectedFilter != .all ? rem(8) : 0)
            .padding(.vertical, rem(4))
            .background(selectedFilter != .all ? MuesliTheme.accent.opacity(MuesliTheme.opacitySubtle) : Color.clear)
            .clipShape(Capsule())
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("Date range")
    }

    // MARK: - 4. LIST

    private func listScroll(groups: [ActivityDayGroup], rows: [String: ActivityRow], selection: String?) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(groups) { group in
                        MuesliListSectionHeader(title: group.header)
                        ForEach(group.entries) { entry in
                            if let row = rows[entry.id] {
                                ActivityRowView(
                                    row: row,
                                    entry: entry,
                                    isSelected: selection == entry.id,
                                    isExpanded: list.expanded.contains(entry.id),
                                    controller: controller,
                                    menuActions: list.actions(for: row, entry: entry, controller: controller,
                                                              onOpen: {}),
                                    onSelect: { list.selection = entry.id },
                                    onActivate: {
                                        list.selection = entry.id
                                        list.runPrimary(row, entry: entry, controller: controller, onOpen: {})
                                    }
                                )
                                .id(entry.id)
                            }
                        }
                    }
                    if !isSearching && appState.hasMoreDictations {
                        Color.clear
                            .frame(height: 1)
                            .onAppear { controller.loadMoreDictations() }
                    }
                }
                .padding(.horizontal, rem(8))
                .padding(.bottom, rem(12))
            }
            .onChange(of: list.scrollTarget) { _, target in
                guard let target else { return }
                proxy.scrollTo(target)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: MuesliTheme.spacing12) {
            Spacer()
            Image(systemName: isSearching ? "magnifyingglass" : "mic.badge.plus")
                .font(.system(size: rem(40), weight: .thin))
                .foregroundStyle(MuesliTheme.textTertiary)
            Text(isSearching ? "No matching dictations" : emptyStateTitle)
                .font(MuesliTheme.title3())
                .foregroundStyle(MuesliTheme.textSecondary)
            Text(isSearching ? (searchError ?? "Try another search") : emptyStateInstruction)
                .font(MuesliTheme.callout())
                .foregroundStyle(MuesliTheme.textTertiary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var emptyStateInstruction: String {
        if appState.dictationOriginFilter != .all
            || selectedFilter != .all
            || appState.dictationApplicationFilter != nil {
            return "Try another source, app, or time range"
        }
        let useCase = appState.config.resolvedOnboardingUseCase
        if appState.config.enablePushToTalk
            && (useCase.includesDictation || !useCase.includesVoiceNotes) {
            return appState.config.dictationStartPrompt
        }
        if useCase.includesVoiceNotes {
            return "Click Record Voice Note to capture your first note"
        }
        return "No dictations yet"
    }

    private var emptyStateTitle: String {
        if let application = appState.dictationApplicationFilter {
            return "No dictations for \(application.name)"
        }
        switch appState.dictationOriginFilter {
        case .all: return "No dictations yet"
        case .thisMac: return "No dictations from this Mac"
        case .fromIPhone: return "No dictations from iPhone"
        }
    }

    // MARK: - 5. ACTIONS AND BAR

    private func runPrimary(_ id: String, state: ListState) {
        guard let row = state.rows[id], let entry = state.entries.first(where: { $0.id == id }) else { return }
        list.runPrimary(row, entry: entry, controller: controller, onOpen: {})
    }

    private func actionSections(_ selected: (ActivityRow, TimelineEntry)?) -> [MuesliActionSection] {
        var sections: [MuesliActionSection] = []
        if let selected {
            let (row, entry) = selected
            sections.append(MuesliActionSection(id: "dictation", title: "Dictation",
                                                actions: list.actions(for: row, entry: entry, controller: controller, onOpen: {})))
        }
        sections.append(MuesliActionSection(id: "screen", title: "Dictations", actions: screenActions()))
        return sections
    }

    private func screenActions() -> [MuesliAction] {
        var actions = [
            MuesliAction(id: "ask", title: "Ask about dictations", symbol: "bubble.left.and.text.bubble.right",
                         shortcut: ActivityShortcuts.ask) {
                list.panel.close()
                chrome.toggleChatPanel()
            },
        ]
        if appState.config.resolvedOnboardingUseCase.includesVoiceNotes {
            let isRecording = appState.isVoiceNoteRecording
            actions.append(MuesliAction(id: "voice-note", title: isRecording ? "Stop voice note" : "Record voice note",
                                        symbol: isRecording ? "stop.fill" : "mic.fill",
                                        isEnabled: appState.dictationState != .transcribing) {
                controller.toggleVoiceNoteRecording()
            })
        }
        actions.append(MuesliAction(id: "range", title: "Date range", symbol: "line.3.horizontal.decrease", children: [
            MuesliActionSection(id: "range-options", actions: availableFilters.map { filter in
                MuesliAction(id: "range-\(filter.label)", title: filter.label,
                             symbol: selectedFilter == filter ? "checkmark" : "calendar") { applyFilter(filter) }
            }),
        ]))
        actions.append(MuesliAction(id: "formatting", title: "App formatting…", symbol: "textformat") {
            controller.openDictationFormattingSettings()
        })
        actions.append(MuesliAction(id: "insights", title: "Open insights", symbol: "chart.bar") {
            controller.openInsights(section: .words)
        })
        return actions
    }

    private func barContent(count: Int, row: ActivityRow?) -> MeetingsActionBarContent {
        var parts = ["\(count) dictation\(count == 1 ? "" : "s")"]
        if selectedFilter != .all { parts.append(selectedFilter.label) }
        if appState.dictationOriginFilter != .all { parts.append(appState.dictationOriginFilter.label) }
        if let application = appState.dictationApplicationFilter { parts.append(application.name) }
        let pastes = !(row?.text ?? "").isEmpty
        return MeetingsActionBarContent(title: "Dictations", detail: parts.joined(separator: " · "),
                                        toast: list.toast,
                                        secondaryLabel: pastes ? "Paste to front app" : nil,
                                        secondaryShortcut: pastes ? ActivityShortcuts.paste : nil,
                                        primaryLabel: row?.primary.label)
    }

    /// Build filter options dynamically based on the date range of actual data.
    private var availableFilters: [HistoryDateFilter] {
        var filters: [HistoryDateFilter] = [.all]
        let calendar = Calendar.current
        let now = Date()

        // Check oldest dictation to determine which filters make sense
        let oldestDate: Date? = appState.dictationRows.last.flatMap { MeetingBrowserLogic.parseDate($0.timestamp) }
            ?? appState.dictationRows.first.flatMap { MeetingBrowserLogic.parseDate($0.timestamp) }

        guard let oldest = oldestDate else { return filters }
        let daysSinceOldest = calendar.dateComponents([.day], from: oldest, to: now).day ?? 0

        // Always show "Last 2 days" if data spans more than today
        if daysSinceOldest >= 1 { filters.append(.last2Days) }
        if daysSinceOldest >= 3 { filters.append(.lastWeek) }
        if daysSinceOldest >= 8 { filters.append(.last2Weeks) }
        if daysSinceOldest >= 15 { filters.append(.lastMonth) }
        if daysSinceOldest >= 31 { filters.append(.last3Months) }

        return filters
    }

    private func applyFilter(_ filter: HistoryDateFilter) {
        selectedFilter = filter
        if filter == .all {
            controller.clearDictationFilter()
        } else {
            controller.filterDictations(from: filter.fromDate(), to: nil)
        }
    }
}
