// ───────────────────────────────────────────────────────────────
// MODULE: Global Search Panel
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI
import MuesliCore

// MARK: - EXCERPT HIGHLIGHT
/// Tints the words a query matched so a reader can see why a row came back. The tint is a
/// background fill rather than coloured text, which keeps the excerpt inside the secondary text
/// role the rest of the row uses.
enum SearchExcerptHighlight {
    /// The query's words of 2 or more letters, lowercased, without duplicates, longest first.
    static func terms(in query: String) -> [String] {
        var seen = Set<String>()
        for word in query.split(whereSeparator: { !($0.isLetter || $0.isNumber) }) {
            let term = word.lowercased()
            guard term.count >= 2 else { continue }
            seen.insert(term)
        }
        return seen.sorted { left, right in
            left.count == right.count ? left < right : left.count > right.count
        }
    }

    /// Ranges in `text` that match any term, case and diacritic insensitive, merged where they
    /// overlap, in text order.
    static func ranges(in text: String, terms: [String]) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        for term in terms where !term.isEmpty {
            var start = text.startIndex
            while start < text.endIndex,
                let match = text.range(of: term, options: [.caseInsensitive, .diacriticInsensitive],
                    range: start..<text.endIndex) {
                found.append(match)
                start = match.upperBound
            }
        }
        return merged(found)
    }

    /// Builds an AttributedString of `text` with a background tint on every matching range.
    static func attributed(_ text: String, terms: [String], background: Color) -> AttributedString {
        var attributed = AttributedString(text)
        for range in ranges(in: text, terms: terms) {
            guard let lower = AttributedString.Index(range.lowerBound, within: attributed),
                let upper = AttributedString.Index(range.upperBound, within: attributed) else { continue }
            attributed[lower..<upper].backgroundColor = background
        }
        return attributed
    }

    /// Sorts the ranges and folds the ones that touch or overlap, so a term that contains another
    /// leaves one tinted run instead of two stacked fills.
    private static func merged(_ ranges: [Range<String.Index>]) -> [Range<String.Index>] {
        let ordered = ranges.sorted { left, right in
            left.lowerBound == right.lowerBound
                ? left.upperBound > right.upperBound : left.lowerBound < right.lowerBound
        }
        var result: [Range<String.Index>] = []
        for range in ordered {
            if let last = result.last, range.lowerBound <= last.upperBound {
                result[result.count - 1] = last.lowerBound..<Swift.max(last.upperBound, range.upperBound)
            } else {
                result.append(range)
            }
        }
        return result
    }
}

// MARK: - 2. KIND PRESENTATION
extension GlobalSearchKind {
    var searchLabel: String {
        switch self {
        case .dictation: "Dictations"
        case .meeting: "Meetings"
        case .command: "Commands"
        case .quill: "Quill"
        case .cotypist: "Cotypist"
        case .screenHistory: "Screen history"
        case .chat: "Chat"
        case .recap: "Recaps"
        case .vidshot: "Vidshots"
        }
    }
    /// The SF Symbol a one-line result row and the scope menu draw for this kind.
    var listSymbol: String {
        switch self {
        case .dictation: "waveform"
        case .meeting: "person.2"
        case .command: "cursorarrow"
        case .quill: "feather"
        case .cotypist: "text.cursor"
        case .screenHistory: "clock.arrow.circlepath"
        case .chat: "bubble.left.and.bubble.right"
        case .recap: "doc.text"
        case .vidshot: "viewfinder"
        }
    }
}

// MARK: - 3. REQUEST
struct GlobalSearchRequest: Equatable {
    var text = ""
    var kind: GlobalSearchKind?
    var app = ""
    var person: MeetingParticipantDraft?
    var period: GlobalSearchPeriod = .all
    var retry = 0
    var showsPeople = false
    func query(now: Date = Date(), calendar: Calendar = .current) -> GlobalSearchQuery {
        let from: Date
        switch period {
        case .all: from = .distantPast
        case .today: from = calendar.startOfDay(for: now)
        case .week: from = calendar.date(byAdding: .day, value: -7, to: now) ?? now
        case .month: from = calendar.date(byAdding: .day, value: -30, to: now) ?? now
        }
        let app = app.trimmingCharacters(in: .whitespacesAndNewlines)
        return .init(text: text, kinds: kind.map { [$0] } ?? Set(GlobalSearchKind.allCases),
                     from: from, until: now, app: app.isEmpty ? nil : app, person: person, limit: person == nil ? 100 : 101)
    }
}

// MARK: - 4. PERIOD
enum GlobalSearchPeriod: String, CaseIterable {
    case all = "Any time", today = "Today", week = "Past 7 days", month = "Past 30 days"
}

// MARK: - 5. PRESENTATION
@MainActor @Observable
final class GlobalSearchPresentation {
    var results: [GlobalSearchResult] = []
    var people: [MeetingParticipantDraft] = []
    private var showingPeople = false
    var selection: String?
    var isLoading = false
    var hasMore = false
    var error: String?
    var unavailableKinds: Set<GlobalSearchKind> = []
    var availabilityMessage: String? {
        guard !unavailableKinds.isEmpty else { return nil }
        let names = unavailableKinds.map(\.searchLabel).sorted().joined(separator: ", ")
        return "Some results unavailable: " + names
    }
    private var generation = UUID()
    private var displayedRevision: [Int64]?

    func refresh(_ request: GlobalSearchRequest, using worker: GlobalSearchWorker, debounce: Bool) async {
        if request.showsPeople && request.person == nil {
            let text = request.text
            await refreshPeople(debounce: debounce) { try await worker.people(matching: text) }
            return
        }
        let revision: (@Sendable () async throws -> [Int64])?
        if request.person != nil { revision = { try await worker.changeToken() } }
        else { revision = nil }
        await refreshResponse(request, debounce: debounce, revision: revision) { try await worker.searchResponse($0) }
    }

    func refreshPeople(debounce: Bool, search: @Sendable () async throws -> [MeetingParticipantDraft]) async {
        let token = UUID()
        generation = token; showingPeople = true; error = nil; unavailableKinds = []; hasMore = false
        if debounce { people = []; selection = nil }
        results = []; isLoading = true
        defer { if generation == token { isLoading = false } }
        do {
            if debounce { try await Task.sleep(for: .milliseconds(200)) }
            let found = try await search()
            try Task.checkCancellation()
            guard generation == token else { return }
            people = found
            if !found.contains(where: { $0.participantIdentifier == selection }) { selection = found.first?.participantIdentifier }
        } catch is CancellationError {} catch {
            guard generation == token, !Task.isCancelled else { return }
            people = []; selection = nil; self.error = "People couldn’t load. Try again."
        }
    }

    func refresh(_ request: GlobalSearchRequest, debounce: Bool,
                 search: @Sendable (GlobalSearchQuery) async throws -> [GlobalSearchResult]) async {
        await refreshResponse(request, debounce: debounce) { .init(results: try await search($0)) }
    }

    func refreshResponse(_ request: GlobalSearchRequest, debounce: Bool,
                         revision: (@Sendable () async throws -> [Int64])? = nil,
                         search: @Sendable (GlobalSearchQuery) async throws -> GlobalSearchResponse) async {
        let token = UUID()
        generation = token
        showingPeople = false; people = []; hasMore = false; displayedRevision = nil
        error = nil
        if request.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && request.person == nil {
            results = []; selection = nil; unavailableKinds = []; isLoading = false; return
        }
        isLoading = true
        if debounce { results = []; selection = nil; unavailableKinds = [] }
        defer { if generation == token { isLoading = false } }
        do {
            if debounce { try await Task.sleep(for: .milliseconds(200)) }
            try Task.checkCancellation()
            var before = try await revision?()
            var response = try await search(request.query())
            var after = try await revision?()
            // Index installation or a concurrent write can change the revision
            // during the initial read. Retry once before publishing a page.
            if before != after {
                try Task.checkCancellation()
                guard generation == token else { return }
                before = after
                response = try await search(request.query())
                after = try await revision?()
            }
            let found = request.person == nil ? response.results : Array(response.results.prefix(100))
            try Task.checkCancellation()
            guard generation == token else { return }
            guard before == after else { throw GlobalSearchError.changedSources }
            results = found
            displayedRevision = after
            hasMore = request.person != nil && response.results.count > 100
            unavailableKinds = response.unavailableKinds
            if !found.contains(where: { $0.id == selection }) { selection = found.first?.id }
        } catch is CancellationError {} catch {
            guard generation == token, !Task.isCancelled else { return }
            results = []; selection = nil; unavailableKinds = []
            self.error = "Search couldn’t load. Try again."
        }
    }

    func loadMore(_ request: GlobalSearchRequest, using worker: GlobalSearchWorker) async {
        guard request.person != nil, hasMore, !isLoading else { return }
        let token = generation
        isLoading = true
        defer { if generation == token { isLoading = false } }
        do {
            let revision = try await worker.changeToken()
            guard !Task.isCancelled, generation == token else { return }
            guard displayedRevision == revision else {
                await refresh(request, using: worker, debounce: false)
                return
            }
            var query = request.query(); query.offset = results.count
            let response = try await worker.searchResponse(query)
            guard !Task.isCancelled, generation == token else { return }
            let currentRevision = try await worker.changeToken()
            guard !Task.isCancelled, generation == token else { return }
            guard currentRevision == revision else {
                await refresh(request, using: worker, debounce: false)
                return
            }
            results.append(contentsOf: response.results.prefix(100))
            hasMore = response.results.count > 100
            unavailableKinds = response.unavailableKinds
        } catch is CancellationError {} catch {
            guard generation == token, !Task.isCancelled else { return }
            self.error = "Search couldn’t load. Try again."
        }
    }

    func move(_ delta: Int) {
        let ids = showingPeople ? people.map(\.participantIdentifier) : results.map(\.id)
        guard !ids.isEmpty else { return }
        let current = ids.firstIndex { $0 == selection } ?? 0
        selection = ids[max(0, min(ids.count - 1, current + delta))]
    }
}

// MARK: - 6. PREVIEW
/// Retain readable text across transient errors, but only a fresh successful
/// resolution permits copying. Navigation/close invalidates in-flight refreshes.
@MainActor @Observable
final class GlobalSearchPreview {
    var text: String?
    var source: GlobalSearchResult?
    var error: String?
    private var generation = UUID()
    func clear() { generation = UUID(); text = nil; source = nil; error = nil }
    func show(_ text: String, source: GlobalSearchResult) {
        clear(); self.text = text; self.source = source
    }
    func refresh(resolve: (GlobalSearchResult) async throws -> GlobalSearchDestination?) async -> Bool {
        guard let source else { return true }
        let token = generation
        do {
            let current = try await resolve(source)
            guard !Task.isCancelled, token == generation else { return true }
            if case .text(let text) = current { self.text = text; error = nil }
            else { clear(); error = "This item is no longer available." }
            return true
        } catch {
            guard !Task.isCancelled, token == generation else { return true }
            self.error = "Preview couldn’t refresh. Retrying…"
            return false
        }
    }
}

// MARK: - 7. PANEL
struct GlobalSearchPanel: View {
    let controller: MuesliController
    let appState: AppState
    @Environment(\.dismiss) private var dismiss
    /// The screenshot reference opens the action panel as the panel appears; the app never does.
    @Environment(\.meetingsListOpenPanel) private var openPanelOnAppear
    @State private var analyticsOpenedResult = false
    @State private var analyticsReported = false
    @State private var analyticsConsent: String?
    @State private var request: GlobalSearchRequest
    @State private var model = GlobalSearchPresentation()
    @State private var opening = false
    @State private var openTask: Task<Void, Never>?
    @State private var preview = GlobalSearchPreview()
    @State private var copied = false
    @State private var navigationError: String?
    @State private var peopleSearchText = ""
    @State private var actions = MuesliActionPanelState()
    /// Bumped when the action panel closes, so the search field takes the caret back.
    @State private var fieldFocusRequest = 0
    @FocusState private var appFilterFocused: Bool

    /// `initialText` is the query the panel opens with; the app opens it empty.
    init(controller: MuesliController, appState: AppState, initialText: String = "") {
        self.controller = controller
        self.appState = appState
        _request = State(initialValue: GlobalSearchRequest(text: initialText))
    }

    private var showsPeopleList: Bool { request.showsPeople && request.person == nil }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: rem(12)) {
                Image(systemName: "magnifyingglass").font(.system(size: rem(22))).foregroundStyle(MuesliTheme.textSecondary)
                GlobalSearchField(text: $request.text, focusRequest: fieldFocusRequest,
                                  onMove: model.move, onSubmit: openSelection, onEscape: close)
                    .frame(height: rem(40))
                if model.isLoading || opening { ProgressView().controlSize(MuesliTheme.controlSize(.small)) }
                scopeMenu
                Button(action: close) { Image(systemName: "xmark").frame(width: rem(28), height: rem(28)) }
                    .buttonStyle(.muesli(.quiet)).accessibilityLabel("Close search")
            }.padding(.horizontal, rem(16)).padding(.vertical, rem(12))
            Divider()
            HStack(spacing: rem(12)) {
                if !request.showsPeople || request.person != nil {
                Picker("Date", selection: $request.period) {
                    ForEach(GlobalSearchPeriod.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden().frame(width: rem(145)).accessibilityLabel("Search date range")
                }
                if !request.showsPeople {
                TextField("", text: $request.app)
                    .textFieldStyle(.plain)
                    .focused($appFilterFocused)
                    .muesliField("Filter by app…", value: request.app, isFocused: appFilterFocused,
                                  leadingSymbol: "magnifyingglass", accessibilityLabel: "Filter by app name or bundle ID")
                    .frame(maxWidth: rem(220))
                }
                if let person = request.person {
                    Button { backToPeople() } label: {
                        Label(person.displayName, systemImage: "chevron.left")
                    }.buttonStyle(.muesli(.quiet)).help("Back to people")
                }
                Spacer()
            }.padding(.horizontal, rem(16)).padding(.vertical, rem(8))
            Divider()
            if let message = navigationError ?? model.availabilityMessage {
                HStack {
                    Text(message).font(MuesliTheme.caption()).foregroundStyle(MuesliTheme.textSecondary)
                    Spacer()
                    Button("Retry") { request.retry += 1 }.buttonStyle(.muesli(.quiet))
                }.padding(.horizontal, rem(16)).padding(.vertical, rem(8))
            }
            if let text = preview.text {
                previewView(text)
            } else if let error = model.error {
                VStack {
                    empty(error)
                    Button("Retry") { request.retry += 1 }.buttonStyle(.muesli(.quiet)).padding(.bottom, rem(24))
                }
            } else if showsPeopleList {
                if model.people.isEmpty {
                    empty(model.isLoading ? "Searching…" : "No people found.")
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(model.people, id: \.participantIdentifier) { person in
                                    personRow(person).id(person.participantIdentifier)
                                }
                            }.padding(.horizontal, rem(8)).padding(.vertical, rem(6))
                        }.onChange(of: model.selection) { _, id in
                            if let id { proxy.scrollTo(id) }
                        }
                    }
                }
            } else if request.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && request.person == nil {
                empty("Search your words, meetings, chats and screen history")
            } else if model.results.isEmpty {
                empty(model.isLoading ? "Searching…" : (model.unavailableKinds.isEmpty
                    ? "No matches. Try another word or filter." : "No verified matches in the available sources."))
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        let terms = SearchExcerptHighlight.terms(in: request.text)
                        LazyVStack(spacing: 0) {
                            ForEach(model.results) { result in resultRow(result, terms: terms).id(result.id) }
                            if model.hasMore {
                                Button("Show more meetings") { loadMore() }
                                    .disabled(model.isLoading).padding(rem(12))
                            }
                        }.padding(.horizontal, rem(8)).padding(.vertical, rem(6))
                    }
                    .onChange(of: model.selection) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
                }
            }
            MuesliActionBar(
                title: "Search",
                detail: GlobalSearchRowLogic.countLine(
                    count: showsPeopleList ? model.people.count : model.results.count,
                    showsPeopleList: showsPeopleList, hasPerson: request.person != nil, hasMore: model.hasMore),
                primaryLabel: primaryLabel,
                onPrimary: openSelection,
                onActions: toggleActions
            )
        }
        .overlay(alignment: .bottomTrailing) {
            if actions.isOpen { actionPanelOverlay }
        }
        .muesliKeyMonitor(isActive: true) { command, _ in handleKey(command) }
        .onChange(of: actions.isOpen) { _, open in
            if !open { fieldFocusRequest &+= 1 }
        }
        .onChange(of: actions.query) { _, _ in actions.selection = nil }
        .font(MuesliTheme.body()).foregroundStyle(MuesliTheme.textPrimary)
        .background(MuesliTheme.backgroundBase)
        // The 80 point screen margin and the 900 point fallback screen stay fixed: they describe the
        // display, not the content. The zoomed height is capped to the screen like the width, but
        // never below the 100% height, so 100% keeps its exact size on every screen.
        .frame(width: min(rem(780), (NSScreen.main?.visibleFrame.width ?? 900) - 80),
               height: max(580, min(rem(580), (NSScreen.main?.visibleFrame.height ?? 900) - 80)))
        .onAppear {
            analyticsConsent = ProductAnalytics.emitter.token()
            if openPanelOnAppear == .actions { actions.open() }
        }
        .onDisappear {
            guard !analyticsReported else { return }
            analyticsReported = true
            ProductAnalytics.emitter.emit(.init(feature: .search, kind: .session_finished,
                fields: [.results: ProductAnalytics.bucket(model.results.count), .opened: analyticsOpenedResult ? .yes : .no]), token: analyticsConsent)
        }
        .task(id: request) {
            openTask?.cancel(); opening = false; preview.clear(); navigationError = nil
            var partialRetryAt = Date().addingTimeInterval(30)
            var revision = try? await controller.globalSearchWorker.changeToken()
            await model.refresh(request, using: controller.globalSearchWorker, debounce: true)
            // Refresh only this bounded, visible query; preserve selection across new captures.
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                let updated = try? await controller.globalSearchWorker.changeToken()
                let retryPartial = !model.unavailableKinds.isEmpty && Date() >= partialRetryAt
                guard updated == nil || updated != revision || retryPartial else { continue }
                revision = updated
                partialRetryAt = Date().addingTimeInterval(30)
                await model.refresh(request, using: controller.globalSearchWorker, debounce: false)
                let refreshed = await preview.refresh { try await controller.globalSearchWorker.destination(for: $0) }
                if !refreshed { revision = nil }
                if preview.text == nil, let error = preview.error { navigationError = error }

            }
        }
        .onDisappear { openTask?.cancel(); preview.clear() }
        .onExitCommand(perform: close)
    }

    // MARK: - Scope menu

    /// The scope as a dropdown accessory of the search field, drawn like the Meetings scope menu.
    private var scopeMenu: some View {
        let current = GlobalSearchScope(request)
        return Menu {
            ForEach(GlobalSearchScope.options, id: \.self) { scope in
                Button {
                    request = scope.applied(to: request)
                } label: {
                    Label(scope.label, systemImage: scope == current ? "checkmark" : scope.symbol)
                }
                if scope == .all { Divider() }
            }
        } label: {
            // A borderless menu draws only the first symbol and text of its label, so the chip,
            // its padding and the chevron are drawn around the menu instead of inside it.
            Label {
                Text(current.label)
                    .font(MuesliTheme.font(size: 13, weight: .medium))
                    .lineLimit(1)
            } icon: {
                MuesliTheme.menuLabelSymbol(current.symbol)
            }
            .foregroundStyle(MuesliTheme.textPrimary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .padding(.leading, rem(10))
        .padding(.trailing, rem(24))
        .frame(minHeight: rem(28))
        .overlay(alignment: .trailing) {
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: rem(9), weight: .semibold))
                .foregroundStyle(MuesliTheme.textSecondary)
                .padding(.trailing, rem(10))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .background(MuesliTheme.surfacePrimary, in: RoundedRectangle(cornerRadius: MuesliTheme.cornerMedium))
        .help("Choose what to search")
        .accessibilityLabel("Search scope")
        .accessibilityValue(current.label)
    }

    // MARK: - Rows

    private func personRow(_ person: MeetingParticipantDraft) -> some View {
        MuesliListRow(
            icon: .avatar(person.displayName),
            title: person.displayName,
            subtitle: person.emailAddress,
            isSelected: person.participantIdentifier == model.selection,
            accessibilityHint: "Show meetings",
            onSelect: { model.selection = person.participantIdentifier },
            onActivate: { model.selection = person.participantIdentifier; openSelection() }
        )
    }

    private func resultRow(_ result: GlobalSearchResult, terms: [String]) -> some View {
        let row = GlobalSearchRowLogic.row(for: result)
        return MuesliListRow(
            icon: row.icon,
            title: row.title,
            subtitle: row.subtitle,
            subtitleHighlights: terms,
            accessories: row.accessories,
            isSelected: result.id == model.selection,
            onSelect: { model.selection = result.id },
            onActivate: { model.selection = result.id; openSelection() }
        )
    }

    // MARK: - Actions

    private var hasSelection: Bool {
        showsPeopleList
            ? model.people.contains { $0.participantIdentifier == model.selection }
            : model.results.contains { $0.id == model.selection }
    }

    private var primaryLabel: String? {
        guard preview.text == nil, hasSelection else { return nil }
        return showsPeopleList ? "Show meetings" : "Open"
    }

    private var actionContext: GlobalSearchActionContext {
        GlobalSearchActionContext(
            scope: GlobalSearchScope(request),
            period: request.period,
            hasSelection: hasSelection,
            showsPeopleList: showsPeopleList,
            hasPerson: request.person != nil,
            hasMore: model.hasMore,
            isPreviewing: preview.text != nil,
            canCopyPreview: preview.error == nil
        )
    }

    private var actionSections: [MuesliActionSection] {
        let context = actionContext
        var filters = [
            MuesliAction(id: "scope", title: GlobalSearchActionLogic.scopeTitle,
                         symbol: "line.3.horizontal.decrease.circle",
                         children: [MuesliActionSection(id: "scopes", actions: GlobalSearchActionLogic.scopes(context).map(action))]),
        ]
        let periods = GlobalSearchActionLogic.periods(context)
        if !periods.isEmpty {
            filters.append(MuesliAction(id: "period", title: GlobalSearchActionLogic.periodTitle, symbol: "calendar",
                                        children: [MuesliActionSection(id: "periods", actions: periods.map(action))]))
        }
        return [
            MuesliActionSection(id: "primary", actions: GlobalSearchActionLogic.primary(context).map(action)),
            MuesliActionSection(id: "filters", title: "Filter", actions: filters),
        ]
    }

    private func action(_ item: GlobalSearchActionItem) -> MuesliAction {
        MuesliAction(id: String(describing: item.id), title: item.title, symbol: item.symbol,
                     shortcut: item.shortcut, isEnabled: item.isEnabled) { perform(item.id) }
    }

    private func perform(_ id: GlobalSearchActionItem.ID) {
        switch id {
        case .open, .showMeetings: openSelection()
        case .copyText:
            guard let text = preview.text, preview.error == nil else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
        case .backToResults: preview.clear()
        case .backToPeople: backToPeople()
        case .showMore: loadMore()
        case .scope(let scope): request = scope.applied(to: request)
        case .period(let period): request.period = period
        }
    }

    private func toggleActions() {
        if actions.isOpen { actions.close() } else { actions.open() }
    }

    private func run(_ action: MuesliAction) {
        guard let action = actions.run(action) else { return }
        action.perform()
    }

    /// Keys of the panel's window. While the action panel is open it takes the arrows, Return and
    /// Escape; otherwise the search field keeps them and only Command-K and action keys come here.
    private func handleKey(_ command: MuesliListCommand) -> Bool {
        let root = actionSections
        if actions.isOpen {
            switch command {
            case .moveUp, .moveDown:
                actions.move(by: command == .moveUp ? -1 : 1, root: root)
            case .activate:
                let current = actions.selectedID(root: root)
                if let action = MuesliActionPanelLogic.flattened(actions.visibleSections(root: root)).first(where: { $0.id == current }) {
                    run(action)
                }
            case .escape:
                actions.back()
            case .shortcut(let shortcut):
                if shortcut == GlobalSearchShortcuts.actions { actions.close(); return true }
                guard let action = MuesliActionPanelLogic.action(for: shortcut, in: actions.currentSections(root: root)) else { return false }
                run(action)
            }
            return true
        }
        switch GlobalSearchKeyLogic.outcome(for: command) {
        case .passThrough:
            return false
        case .toggleActions:
            toggleActions()
            return true
        case .action(let shortcut):
            guard let action = MuesliActionPanelLogic.action(for: shortcut, in: root) else { return false }
            run(action)
            return true
        }
    }

    private var actionPanelOverlay: some View {
        let root = actionSections
        return ZStack(alignment: .bottomTrailing) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { actions.close() }
                .accessibilityHidden(true)
            MuesliActionPanel(
                pageTitle: actions.pageTitle,
                sections: actions.visibleSections(root: root),
                selectedID: actions.selectedID(root: root),
                query: $actions.query,
                onRun: { run($0) }
            )
            .padding(.trailing, rem(8))
            .padding(.bottom, rem(MuesliActionBar.height) + rem(6))
        }
    }

    private func backToPeople() {
        request.person = nil
        request.text = peopleSearchText
    }

    private func loadMore() {
        Task { await model.loadMore(request, using: controller.globalSearchWorker) }
    }

    private func empty(_ message: String) -> some View {
        Text(message).font(MuesliTheme.body()).foregroundStyle(MuesliTheme.textSecondary)
            .multilineTextAlignment(.center).padding(rem(28)).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func previewView(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: rem(12)) {
            HStack {
                Button("Back to results") { preview.clear() }
                Spacer()
                Button(copied ? "Copied" : "Copy text") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    copied = true
                }.disabled(preview.error != nil)
            }.buttonStyle(.muesli(.quiet))
            if let error = preview.error {
                Text(error).font(MuesliTheme.caption()).foregroundStyle(MuesliTheme.textSecondary)
            }
            if let result = preview.source {
                Text(result.kind.searchLabel + " · " + result.date.formatted(date: .abbreviated, time: .shortened))
                    .font(MuesliTheme.headline())
            }
            ScrollView { Text(text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
        }.padding(rem(20)).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func close() { openTask?.cancel(); dismiss() }

    private func openSelection() {
        if request.showsPeople && request.person == nil {
            guard let person = model.people.first(where: { $0.participantIdentifier == model.selection }) else { return }
            peopleSearchText = request.text
            request.text = ""; request.person = person; request.kind = .meeting; request.period = .all
            return
        }
        guard !opening, let result = model.results.first(where: { $0.id == model.selection }) else { return }
        opening = true
        navigationError = nil
        openTask = Task { @MainActor in
            defer { if !Task.isCancelled { opening = false } }
            do {
                let resolved = try await controller.globalSearchWorker.resolveDestination(for: result)
                guard !Task.isCancelled else { return }
                let destination: GlobalSearchDestination
                switch resolved {
                case .available(let value): destination = value
                case .missing: navigationError = "This item is no longer available."; return
                case .unavailable: navigationError = "This item is temporarily unavailable. Try again."; return
                }
                analyticsOpenedResult = true
                switch destination {
                case .text(let text): preview.show(text, source: result); copied = false
                case .meeting(let record):
                    controller.clearSearch()
                    appState.selectedTab = .meetings
                    appState.meetingDetailReturnDestination = .meetings
                    appState.selectedMeetingID = record.id
                    appState.selectedMeetingRecord = record
                    appState.meetingChatDocumentTarget = nil
                    // A search result carries the words the operator typed, so the meeting can show them.
                    appState.meetingSearchTarget = MeetingSearchTarget(meetingID: record.id, query: request.text)
                    appState.meetingsNavigationState = .document(record.id)
                    dismiss()
                case .chat(let id):
                    controller.clearSearch()
                    controller.showMeetingChat()
                    controller.meetingChatCoordinator.selectChat(id: id)
                    dismiss()
                case .capture(let capture):
                    controller.clearSearch()
                    appState.openTimeTurnerCapture(capture)
                    dismiss()
                case .vidshot(let id):
                    controller.clearSearch()
                    appState.vidshotDetailReturnsToTimeline = false
                    appState.selectedVidshotID = id
                    appState.selectedTab = .vidshots
                    dismiss()
                case .recap(let recap):
                    controller.clearSearch()
                    appState.openTimeTurnerRecap(recap)
                    dismiss()
                }
            } catch {
                guard !Task.isCancelled else { return }
                navigationError = "This item couldn’t be opened. Try again."
            }
        }
    }
}

// MARK: - 8. SEARCH FIELD
/// Keep native editing/undo/IME; handle navigation only after composition has finished.
private struct GlobalSearchField: NSViewRepresentable {
    @Binding var text: String
    /// A new value puts the caret back in the field, after the action panel had it.
    var focusRequest = 0
    let onMove: (Int) -> Void
    let onSubmit: () -> Void
    let onEscape: () -> Void
    // A stored property, read when the parent builds this value, so a zoom change rebuilds it and
    // reaches updateNSView. Reading the zoom only inside updateNSView would not be tracked.
    var zoom: CGFloat = MuesliTheme.zoom.factor
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.isBordered = false; field.drawsBackground = false
        field.font = AppFonts.regular(22 * zoom)
        context.coordinator.appliedZoom = zoom
        field.placeholderString = "Search all history…"
        field.setAccessibilityLabel("Search all history")
        field.delegate = context.coordinator
        DispatchQueue.main.async { [weak field] in
            guard let field, let window = field.window else { return }
            window.makeFirstResponder(field)
        }
        return field
    }
    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.appliedFocusRequest != focusRequest {
            context.coordinator.appliedFocusRequest = focusRequest
            DispatchQueue.main.async { [weak field] in
                guard let field, let window = field.window else { return }
                window.makeFirstResponder(field)
            }
        }
        if context.coordinator.appliedZoom != zoom {
            field.font = AppFonts.regular(22 * zoom)
            context.coordinator.appliedZoom = zoom
        }
        field.textColor = NSColor(MuesliTheme.textPrimary)
        if field.stringValue != text, (field.currentEditor() as? NSTextView)?.hasMarkedText() != true { field.stringValue = text }
    }
    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: GlobalSearchField
        var appliedZoom: CGFloat?
        var appliedFocusRequest: Int
        init(_ parent: GlobalSearchField) { self.parent = parent; appliedFocusRequest = parent.focusRequest }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            parent.text = field.stringValue
        }
        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard !textView.hasMarkedText() else { return false }
            switch selector {
            case #selector(NSResponder.moveDown(_:)): parent.onMove(1)
            case #selector(NSResponder.moveUp(_:)): parent.onMove(-1)
            case #selector(NSResponder.insertNewline(_:)): parent.onSubmit()
            case #selector(NSResponder.cancelOperation(_:)): parent.onEscape()
            default: return false
            }
            return true
        }
    }
}
