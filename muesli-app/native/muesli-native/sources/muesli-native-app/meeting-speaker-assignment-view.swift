// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Speaker Assignment View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AppKit
import SwiftUI
import MuesliCore

// MARK: - 2. MEETING SPEAKER NAMES MODEL

/// Reads the names of one meeting for the detail view.
typealias MeetingSpeakerNamesLoader = @MainActor (Int64, MuesliController) async -> MeetingSpeakerNamesModel

/// The names one meeting's speaker labels carry, plus every choice the operator makes about them.
///
/// The saved transcript keeps generic labels so it survives a rename, so every reader applies these
/// names at display time instead of rewriting the text. Voice prints are read only to learn which
/// route a label came from: no embedding is kept here, and names are never cached outside this model.
@MainActor
@Observable
final class MeetingSpeakerNamesModel {
    struct LoadKey: Equatable {
        let meetingID: Int64
        let transcript: String
    }

    private struct Snapshot: Sendable {
        let names: [String: String]
        let assignments: [SpeakerAssignment]
        let routes: [String: SpeakerAudioRoute]
        let personNames: [String: String]
    }

    let meetingID: Int64
    private let url: URL
    private var routes: [String: SpeakerAudioRoute] = [:]
    private(set) var names: [String: String] = [:]
    private(set) var assignments: [SpeakerAssignment] = []
    private(set) var personNames: [String: String] = [:]
    private(set) var errorMessage: String?

    init(meetingID: Int64, databaseURL: URL) {
        self.meetingID = meetingID
        self.url = databaseURL
    }

    /// A model whose first read is already done, so a view never shows generic labels first.
    static func loaded(meetingID: Int64, controller: MuesliController) async -> MeetingSpeakerNamesModel {
        let model = MeetingSpeakerNamesModel(
            meetingID: meetingID,
            databaseURL: controller.speakerIdentityStore.resolvedDatabaseURL
        )
        await model.reload()
        return model
    }

    /// Nil when the caller's task was cancelled during the read, so an older meeting's names never replace a newer one's.
    static func loadedUnlessCancelled(
        meetingID: Int64,
        controller: MuesliController,
        load: MeetingSpeakerNamesLoader? = nil
    ) async -> MeetingSpeakerNamesModel? {
        let model: MeetingSpeakerNamesModel
        if let load {
            model = await load(meetingID, controller)
        } else {
            model = await loaded(meetingID: meetingID, controller: controller)
        }
        return Task.isCancelled ? nil : model
    }

    /// Re-reads the names and the suggestions. A failed read keeps what is already on screen.
    func reload() async {
        let meetingID = self.meetingID
        let url = databaseURL
        let snapshot = try? await Task.detached(priority: .userInitiated) { () -> Snapshot in
            let store = DictationStore(databaseURL: url)
            let names = try store.speakerDisplayNames(meetingID: meetingID)
            let assignments = try store.speakerAssignments(meetingID: meetingID)
            let prints = try store.speakerVoiceprints(meetingID: meetingID)
            var routes: [String: SpeakerAudioRoute] = [:]
            // The route is the only thing worth keeping from a print; the vector stays in this task.
            for voiceprint in prints where routes[voiceprint.speakerLabel] == nil {
                routes[voiceprint.speakerLabel] = voiceprint.route
            }
            var personNames: [String: String] = [:]
            for person in try store.peopleWithVoices() where personNames[person.personID] == nil {
                personNames[person.personID] = person.displayName
            }
            return Snapshot(
                names: names,
                assignments: assignments,
                routes: routes,
                personNames: personNames
            )
        }.value
        guard let snapshot else {
            errorMessage = "Speaker names could not be loaded."
            return
        }
        names = snapshot.names
        assignments = snapshot.assignments
        routes = snapshot.routes
        personNames = snapshot.personNames
        errorMessage = nil
    }

    func displayName(for label: String) -> String {
        SpeakerNameLayer.displayName(for: label, names: names)
    }

    /// A stored voice earned this name, which is what the waveform beside the label marks.
    func isVoiceName(_ label: String) -> Bool {
        assignments.contains {
            $0.speakerLabel == label && $0.state == .applied && $0.source == .voice
        }
    }

    func assignedPersonID(for label: String) -> String? {
        assignments.first { $0.speakerLabel == label && $0.state == .applied }?.personID
    }

    var suggestions: [SpeakerAssignment] {
        assignments
            .filter { $0.state == .suggested }
            .sorted { $0.speakerLabel < $1.speakerLabel }
    }

    /// The route a label was recorded on, which every write needs because a label alone is ambiguous.
    func route(for label: String) -> SpeakerAudioRoute {
        if let route = routes[label] {
            return route
        }
        if let route = assignments.first(where: { $0.speakerLabel == label })?.route {
            return route
        }
        return label.hasPrefix("Local speaker") ? .microphone : .system
    }

    /// The route of the row a label already carries, which can sit on another route than the label's
    /// print. The applied row wins, because a rejection or a clear from the label acts on the shown name.
    private func assignmentRoute(for label: String) -> SpeakerAudioRoute {
        assignments.first(where: { $0.speakerLabel == label && $0.state == .applied })?.route
            ?? assignments.first(where: { $0.speakerLabel == label })?.route
            ?? route(for: label)
    }

    func assign(label: String, personID: String) async {
        let route = route(for: label)
        let meetingID = self.meetingID
        let saved = await save { store in
            // These choices never run the matcher, so the config closure is never read.
            let service = SpeakerAssignmentService(store: store, config: { AppConfig() })
            try service.assign(meetingID: meetingID, route: route, label: label, personID: personID)
        }
        await reload()
        // A successful reload clears the message, so a failed change is reported after it.
        if !saved {
            errorMessage = "That change could not be saved."
        }
    }

    func accept(label: String, route: SpeakerAudioRoute? = nil, personID: String? = nil) async {
        let chosenRoute = route ?? assignmentRoute(for: label)
        let meetingID = self.meetingID
        let saved = await save { store in
            // These choices never run the matcher, so the config closure is never read.
            let service = SpeakerAssignmentService(store: store, config: { AppConfig() })
            try service.accept(meetingID: meetingID, route: chosenRoute, label: label, personID: personID)
        }
        await reload()
        if !saved {
            errorMessage = "That change could not be saved."
        }
    }

    func reject(label: String, personID: String, route: SpeakerAudioRoute? = nil) async {
        let chosenRoute = route ?? assignmentRoute(for: label)
        let meetingID = self.meetingID
        let saved = await save { store in
            // These choices never run the matcher, so the config closure is never read.
            let service = SpeakerAssignmentService(store: store, config: { AppConfig() })
            try service.reject(meetingID: meetingID, route: chosenRoute, label: label, personID: personID)
        }
        await reload()
        if !saved {
            errorMessage = "That change could not be saved."
        }
    }

    /// Clearing drops the name and stops the label's own print teaching, so the next match cannot put the
    /// name back from it. A transcript that was already written is left untouched.
    func clear(label: String) async {
        let route = assignmentRoute(for: label)
        let meetingID = self.meetingID
        let saved = await save { store in
            // These choices never run the matcher, so the config closure is never read.
            let service = SpeakerAssignmentService(store: store, config: { AppConfig() })
            try service.clear(meetingID: meetingID, route: route, label: label)
        }
        await reload()
        if !saved {
            errorMessage = "That change could not be saved."
        }
    }

    /// Names a label after a person nobody has yet, in one write that also adds them to the meeting's
    /// people, and throws, writing nothing, when it cannot: a blank name, an address, a number, a speaker
    /// label, a label that is not a numbered speaker, or a name someone already has.
    func addPerson(label: String, name: String) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw MeetingSpeakerNamesError.blankName }
        if let problem = SpeakerNameLayer.newPersonNameProblem(trimmed) { throw problem }
        // A reserved or unnumbered label describes the recording, so no person is ever named after it.
        guard SpeakerNameLayer.isGenericSpeakerLabel(label) else { throw MeetingSpeakerNamesError.unnameableLabel }
        let route = route(for: label)
        let meetingID = self.meetingID
        let url = databaseURL
        try await Task.detached(priority: .userInitiated) {
            _ = try DictationStore(databaseURL: url).confirmSpeakerAsNewPerson(
                meetingID: meetingID, route: route, label: label, name: trimmed
            )
        }.value
        await reload()
    }

    var databaseURL: URL { url }

    /// Runs one speaker choice off the main actor, so a store write never stalls the transcript.
    private func save(_ change: @escaping @Sendable (DictationStore) throws -> Void) async -> Bool {
        let url = databaseURL
        do {
            try await Task.detached(priority: .userInitiated) {
                try change(DictationStore(databaseURL: url))
            }.value
            return true
        } catch {
            return false
        }
    }
}

/// Why the model refused to add a person before it wrote anything.
enum MeetingSpeakerNamesError: Error, Equatable {
    case blankName
    case unnameableLabel
}

// MARK: - 3. MEETING SPEAKER ASSIGNMENT VIEW

/// The person picker behind "Who is this…", sized as a popover that never covers the transcript.
struct MeetingSpeakerAssignmentView: View {
    let label: String
    let currentPersonID: String?
    let databaseURL: URL
    let onChoose: (String) -> Void
    let onCancel: () -> Void
    /// Names the label after a new person with this name. Nil leaves the Add row out.
    var onAddPerson: ((String) async throws -> Void)?

    /// A person row of plain strings, because the store read happens off the main actor.
    private struct Row: Identifiable, Sendable {
        let personID: String
        let displayName: String
        var id: String { personID }
    }

    static var width: CGFloat { rem(300) }
    static var rowHeight: CGFloat { rem(32) }
    /// Rows shown before the list scrolls, so a long list keeps the popover about one screen tall.
    static let visibleRowLimit = 8
    /// The height a message takes in place of rows, so a state change barely moves the popover.
    static var messageHeight: CGFloat { rem(64) }
    /// The most people one read returns; a full read says so instead of cutting the list silently.
    static let readLimit = 50

    @State private var query = ""
    @State private var rows: [Row] = []
    @State private var loadedQuery: String?
    @State private var loadFailed = false
    @State private var hasLoaded = false
    @State private var highlightedID: String?
    @State private var addError: String?
    @State private var isAdding = false

    var body: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
            Text("Who is \(label)?")
                .font(MuesliTheme.headline())
                .foregroundStyle(MuesliTheme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
                .accessibilityAddTraits(.isHeader)
            SpeakerPickerSearchField(
                text: $query,
                onMove: { delta in
                    highlightedID = Self.movedHighlight(
                        highlightedID, by: delta, in: Self.rowIDs(personIDs: rows.map(\.personID), addName: addName)
                    )
                },
                onSubmit: chooseHighlighted,
                onEscape: onCancel
            )
            .frame(maxWidth: .infinity)
            list
            if let addError {
                PeopleErrorLine(message: addError)
            }
            HStack(alignment: .center, spacing: MuesliTheme.spacing8) {
                if Self.isReadCapped(rowCount: rows.count) {
                    Text("Showing \(Self.readLimit). Type to narrow.")
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Button(action: onCancel) {
                    Text("Cancel")
                        .font(MuesliTheme.captionMedium())
                        .padding(.horizontal, MuesliTheme.spacing12)
                        .frame(minHeight: rem(28))
                }
                .buttonStyle(.muesli(.secondary))
            }
        }
        .padding(MuesliTheme.spacing16)
        .frame(width: Self.width)
        .task(id: query) { await loadRows() }
        .onChange(of: query) { _, _ in addError = nil }
    }

    /// The name the Add row offers right now, or nil when the row is hidden.
    private var addName: String? {
        Self.offeredAddName(canAdd: onAddPerson != nil, query: query, loadedQuery: loadedQuery, names: rows.map(\.displayName))
    }

    @ViewBuilder
    private var list: some View {
        let addName = self.addName
        switch Self.listState(loaded: hasLoaded, failed: loadFailed, rowCount: rows.count, query: query, showsAdd: addName != nil) {
        case .failed:
            message { PeopleErrorLine(message: "People could not be loaded.") }
        case .loading:
            message {
                ProgressView()
                    .controlSize(MuesliTheme.controlSize(.small))
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("Loading people")
            }
        case .empty(let text):
            message {
                Text(text)
                    .font(MuesliTheme.callout())
                    .foregroundStyle(MuesliTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .rows:
            // A popover takes its content's ideal height, and a bare scroll view has almost none,
            // so the list states its own height: one row per person up to the limit, then it scrolls.
            // With no people the Add row takes the place of the no-match message, in the message's height.
            if rows.isEmpty, let addName {
                addButton(addName)
                    .frame(maxWidth: .infinity, minHeight: Self.messageHeight, alignment: .center)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(rows) { row in
                                personButton(row)
                                    .id(row.personID)
                            }
                            if let addName {
                                addButton(addName)
                                    .id(Self.addRowID)
                            }
                        }
                    }
                    .frame(height: Self.listHeight(rowCount: rows.count, showsAdd: addName != nil))
                    // Keyboard movement is instant, so the highlighted row scrolls in without animation.
                    .onChange(of: highlightedID) { _, id in
                        if let id { proxy.scrollTo(id) }
                    }
                }
            }
        }
    }

    private func message<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(.horizontal, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, minHeight: Self.messageHeight, alignment: .leading)
    }

    /// What the picker list shows.
    enum ListState: Equatable {
        case failed
        case loading
        case empty(String)
        case rows
    }

    static func listState(loaded: Bool, failed: Bool, rowCount: Int, query: String, showsAdd: Bool = false) -> ListState {
        if failed { return .failed }
        guard rowCount == 0, !showsAdd else { return .rows }
        // The first read waits out the typing pause, so until it lands an empty list says nothing.
        guard loaded else { return .loading }
        return .empty(
            query.isEmpty
                ? "No people yet. Add people to a meeting first."
                : "No one matches that search."
        )
    }

    /// The list grows one row per person and scrolls past the limit; without rows a message
    /// takes the same place.
    static func listHeight(rowCount: Int, showsAdd: Bool = false) -> CGFloat {
        guard rowCount > 0 else { return messageHeight }
        return CGFloat(min(rowCount + (showsAdd ? 1 : 0), visibleRowLimit)) * rowHeight
    }

    static func isReadCapped(rowCount: Int) -> Bool {
        rowCount >= readLimit
    }

    /// Up and Down move one row and stop at the ends, the way the app's global search does.
    static func movedHighlight(_ current: String?, by delta: Int, in ids: [String]) -> String? {
        guard !ids.isEmpty else { return nil }
        guard let current, let index = ids.firstIndex(of: current) else {
            return delta < 0 ? ids.last : ids.first
        }
        return ids[max(0, min(ids.count - 1, index + delta))]
    }

    /// A new read keeps the highlighted person when they are still listed, and otherwise starts at
    /// the first match, so typing part of a name and pressing Return picks the best match.
    static func keptHighlight(_ current: String?, in ids: [String]) -> String? {
        if let current, ids.contains(current) { return current }
        return ids.first
    }

    /// Return picks only from rows read for the text now in the field. Within the typing pause the
    /// rows still answer the previous text, and picking from them would name the wrong person.
    static func returnChoice(highlighted: String?, ids: [String], loadedQuery: String?, query: String) -> String? {
        guard loadedQuery == query, let highlighted, ids.contains(highlighted) else { return nil }
        return highlighted
    }

    /// The row id the Add row takes in the highlight. Person ids carry a prefix, so none can equal it.
    static let addRowID = "add-person"

    /// What Return picks.
    enum Choice: Equatable {
        case person(String)
        case addPerson(String)
    }

    /// The name the Add row offers, or nil when the row stays hidden: nothing typed, rows that answer an
    /// earlier text, a person who already has the name (compared without case or accents), or a value that
    /// is an address, a number or a speaker label and so is never a name.
    static func addRowName(query: String, loadedQuery: String?, names: [String]) -> String? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, loadedQuery == query else { return nil }
        guard SpeakerNameLayer.newPersonNameProblem(trimmed) == nil else { return nil }
        let taken = names.contains {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
                .compare(trimmed, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
        return taken ? nil : trimmed
    }

    /// The Add row's name, or nil when the picker was given no way to add.
    static func offeredAddName(canAdd: Bool, query: String, loadedQuery: String?, names: [String]) -> String? {
        guard canAdd else { return nil }
        return addRowName(query: query, loadedQuery: loadedQuery, names: names)
    }

    /// Every row the keys move over, the Add row last.
    static func rowIDs(personIDs: [String], addName: String?) -> [String] {
        addName == nil ? personIDs : personIDs + [addRowID]
    }

    /// The highlight after a read. An Add highlight does not outlive a read that lists people, so typing
    /// on from the Add row, then pressing Return, picks the best match and never adds by accident.
    static func highlightAfterRead(_ current: String?, personIDs: [String], addName: String?) -> String? {
        let kept = current == addRowID && !personIDs.isEmpty ? nil : current
        return keptHighlight(kept, in: rowIDs(personIDs: personIDs, addName: addName))
    }

    /// What Return picks: a person as `returnChoice` decides, or the Add row once the rows answer the text.
    static func returnSelection(
        highlighted: String?, ids: [String], addName: String?, loadedQuery: String?, query: String
    ) -> Choice? {
        if highlighted == addRowID {
            guard let addName, loadedQuery == query else { return nil }
            return .addPerson(addName)
        }
        return returnChoice(highlighted: highlighted, ids: ids, loadedQuery: loadedQuery, query: query).map(Choice.person)
    }

    /// The error line when an add fails.
    static func addFailureMessage(_ error: Error) -> String {
        if case DictationStoreError.personNameTaken = error {
            return "Someone already has that name."
        }
        return "That person could not be added."
    }

    /// Runs one add and returns the error line to show, or nil when it went through.
    static func performAdd(name: String, using add: (String) async throws -> Void) async -> String? {
        do {
            try await add(name)
            return nil
        } catch {
            return addFailureMessage(error)
        }
    }

    private func chooseAdd(_ name: String) {
        guard let onAddPerson, !isAdding else { return }
        isAdding = true
        addError = nil
        Task {
            let message = await Self.performAdd(name: name, using: onAddPerson)
            isAdding = false
            addError = message
        }
    }

    private func chooseHighlighted() {
        guard let choice = Self.returnSelection(
            highlighted: highlightedID,
            ids: rows.map(\.personID),
            addName: addName,
            loadedQuery: loadedQuery,
            query: query
        ) else { return }
        switch choice {
        case .person(let personID): onChoose(personID)
        case .addPerson(let name): chooseAdd(name)
        }
    }

    private func personButton(_ row: Row) -> some View {
        let isCurrent = row.personID == currentPersonID
        let isHighlighted = row.personID == highlightedID
        // The checkmark column exists only while the current person is listed, so a list without
        // one starts its names on the search text edge.
        let showsCheckColumn = currentPersonID.map { id in rows.contains { $0.personID == id } } ?? false
        return Button {
            onChoose(row.personID)
        } label: {
            HStack(spacing: MuesliTheme.spacing8) {
                if showsCheckColumn {
                    // A fixed slot keeps every name on one edge whether or not its row is current.
                    Image(systemName: "checkmark")
                        .font(.system(size: rem(11), weight: .semibold))
                        .foregroundStyle(MuesliTheme.accentText)
                        .opacity(isCurrent ? 1 : 0)
                        .frame(width: rem(12))
                        .accessibilityHidden(true)
                }
                Text(row.displayName)
                    .font(MuesliTheme.body())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: MuesliTheme.spacing8)
                if isHighlighted {
                    Image(systemName: "return")
                        .font(.system(size: rem(11), weight: .semibold))
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: Self.rowHeight, alignment: .leading)
            .background(
                isHighlighted ? MuesliTheme.surfaceSelected : Color.clear,
                in: RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
            )
            // Ultra Dark's selection fill sits close to black, so the highlight also takes the outline.
            .muesliSelectionOutline(isHighlighted && MuesliTheme.appearance.ultraDark)
            .contentShape(Rectangle())
        }
        // One highlight follows both the pointer and the arrow keys, so two rows never look chosen.
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { highlightedID = row.personID }
        }
        .accessibilityLabel(row.displayName)
        .accessibilityValue(isCurrent ? "Current name" : "")
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
    }

    /// The row that adds the typed name as a new person, drawn as a person row so the list reads as one.
    private func addButton(_ name: String) -> some View {
        let isHighlighted = highlightedID == Self.addRowID
        let showsCheckColumn = currentPersonID.map { id in rows.contains { $0.personID == id } } ?? false
        return Button {
            chooseAdd(name)
        } label: {
            HStack(spacing: MuesliTheme.spacing8) {
                if showsCheckColumn {
                    Color.clear.frame(width: rem(12))
                        .accessibilityHidden(true)
                }
                Text("Add \"\(name)\"")
                    .font(MuesliTheme.body())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: MuesliTheme.spacing8)
                if isHighlighted {
                    Image(systemName: "return")
                        .font(.system(size: rem(11), weight: .semibold))
                        .foregroundStyle(MuesliTheme.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: Self.rowHeight, alignment: .leading)
            .background(
                isHighlighted ? MuesliTheme.surfaceSelected : Color.clear,
                in: RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
            )
            .muesliSelectionOutline(isHighlighted && MuesliTheme.appearance.ultraDark)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside { highlightedID = Self.addRowID }
        }
        .accessibilityLabel("Add \(name) as a new person")
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
    }

    /// A pause after the last keystroke keeps typing from starting one query per key.
    private func loadRows() async {
        do {
            try await Task.sleep(for: .milliseconds(200))
        } catch {
            return
        }
        let text = query
        let url = databaseURL
        let limit = Self.readLimit
        let found = try? await Task.detached(priority: .userInitiated) { () -> [Row] in
            let store = DictationStore(databaseURL: url)
            return try store.searchMeetingPeople(query: text, limit: limit).compactMap { draft -> Row? in
                guard let personID = draft.personID else { return nil }
                return Row(personID: personID, displayName: draft.displayName)
            }
        }.value
        // A newer keystroke owns the list now, so this stale answer is dropped.
        guard !Task.isCancelled else { return }
        guard let found else {
            loadFailed = true
            rows = []
            loadedQuery = nil
            highlightedID = nil
            return
        }
        loadFailed = false
        rows = found
        loadedQuery = text
        let add = Self.offeredAddName(canAdd: onAddPerson != nil, query: text, loadedQuery: text, names: found.map(\.displayName))
        highlightedID = Self.highlightAfterRead(highlightedID, personIDs: found.map(\.personID), addName: add)
        hasLoaded = true
    }
}

/// The picker's search field. A native field keeps editing, undo and input methods; Up, Down,
/// Return and Escape drive the list only once no input method is composing text.
struct SpeakerPickerSearchField: NSViewRepresentable {
    @Binding var text: String
    let onMove: (Int) -> Void
    let onSubmit: () -> Void
    let onEscape: () -> Void
    // A stored property, read when the parent builds this value, so a zoom change rebuilds it and
    // reaches updateNSView. Reading the zoom only inside updateNSView would not be tracked.
    var zoom: CGFloat = MuesliTheme.zoom.factor

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSTextField {
        let field = NSTextField()
        field.bezelStyle = .roundedBezel
        field.font = AppFonts.regular(14 * zoom)
        context.coordinator.appliedZoom = zoom
        field.placeholderString = "Search people"
        field.setAccessibilityLabel("Search people")
        field.lineBreakMode = .byTruncatingTail
        field.cell?.usesSingleLineMode = true
        field.delegate = context.coordinator
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // Typing goes straight into the search, so the field takes focus once the popover is up.
        DispatchQueue.main.async { [weak field] in
            guard let field, let window = field.window else { return }
            window.makeFirstResponder(field)
        }
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.appliedZoom != zoom {
            field.font = AppFonts.regular(14 * zoom)
            context.coordinator.appliedZoom = zoom
        }
        if field.stringValue != text, (field.currentEditor() as? NSTextView)?.hasMarkedText() != true {
            field.stringValue = text
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SpeakerPickerSearchField
        var appliedZoom: CGFloat?

        init(_ parent: SpeakerPickerSearchField) {
            self.parent = parent
        }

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

// MARK: - 4. MEETING SPEAKER LABEL MENU

/// The speaker line of a transcript bubble as a menu: name the label, or take a name back.
struct MeetingSpeakerLabelMenu: View {
    let label: String
    let model: MeetingSpeakerNamesModel

    @State private var showPicker = false

    var body: some View {
        Menu {
            Button("Who is this…") { showPicker = true }
            if let personID = model.assignedPersonID(for: label) {
                Divider()
                Button("Not \(model.displayName(for: label))") {
                    Task { await model.reject(label: label, personID: personID) }
                }
                Button("Clear name") {
                    Task { await model.clear(label: label) }
                }
            }
        } label: {
            speakerLabel
        }
        .menuStyle(.borderlessButton)
        // The indicator is what says the name opens choices; a hidden one leaves a plain label.
        .menuIndicator(.visible)
        .fixedSize()
        .popover(isPresented: $showPicker, arrowEdge: .bottom) {
            MeetingSpeakerAssignmentView(
                label: label,
                currentPersonID: model.assignedPersonID(for: label),
                databaseURL: model.databaseURL,
                onChoose: { personID in
                    showPicker = false
                    Task { await model.assign(label: label, personID: personID) }
                },
                onCancel: { showPicker = false },
                onAddPerson: { name in
                    try await model.addPerson(label: label, name: name)
                    showPicker = false
                }
            )
        }
        .accessibilityLabel("Speaker \(model.displayName(for: label)), change name")
    }

    private var speakerLabel: some View {
        HStack(spacing: MuesliTheme.spacing4) {
            Text(model.displayName(for: label))
                .font(MuesliTheme.font(size: 11, weight: .medium))
                .foregroundStyle(MuesliTheme.textTertiary)
            if model.isVoiceName(label) {
                Image(systemName: "waveform")
                    .font(.system(size: rem(9)))
                    .foregroundStyle(MuesliTheme.textTertiary)
                    .help("Named from a stored voice")
                    .accessibilityLabel("Named from a stored voice")
            }
        }
        // A line of 10 pt text is too small to hit, so the menu keeps a full 28 pt target.
        .frame(minHeight: rem(28))
        .contentShape(Rectangle())
    }
}

// MARK: - 5. MEETING SPEAKER SUGGESTION CHIPS

/// Proposed names waiting for review, shown above the transcript they would rename.
struct MeetingSpeakerSuggestionChips: View {
    let model: MeetingSpeakerNamesModel

    var body: some View {
        if model.suggestions.isEmpty && model.errorMessage == nil {
            EmptyView()
        } else {
            VStack(alignment: .leading, spacing: MuesliTheme.spacing4) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: MuesliTheme.spacing8) {
                        // One label can be suggested on more than one route, so rows key on position.
                        ForEach(Array(model.suggestions.enumerated()), id: \.offset) { _, row in
                            chip(for: row)
                        }
                    }
                }
                if let message = model.errorMessage {
                    PeopleErrorLine(message: message)
                }
            }
            .padding(.vertical, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func chip(for row: SpeakerAssignment) -> some View {
        let name = model.personNames[row.personID] ?? "a known voice"
        return HStack(spacing: MuesliTheme.spacing8) {
            // The proposed name is the decision, so it carries the weight and the label reads as context.
            Text("\(row.speakerLabel) may be \(Text(name).font(MuesliTheme.captionMedium()))")
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.accentText)
                .lineLimit(1)
            Button {
                Task { await model.accept(label: row.speakerLabel, route: row.route, personID: row.personID) }
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: rem(11), weight: .semibold))
                    .foregroundStyle(MuesliTheme.accentText)
                    .frame(width: rem(28), height: rem(28))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .help("Use this name")
            .accessibilityLabel("Use \(name) for \(row.speakerLabel)")
            Button {
                Task { await model.reject(label: row.speakerLabel, personID: row.personID, route: row.route) }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: rem(11), weight: .semibold))
                    .foregroundStyle(MuesliTheme.accentText)
                    .frame(width: rem(28), height: rem(28))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .help("Not this person")
            .accessibilityLabel("\(row.speakerLabel) is not \(name)")
        }
        .padding(.leading, MuesliTheme.spacing12)
        .padding(.trailing, MuesliTheme.spacing4)
        .background(MuesliTheme.accentSubtle)
        .clipShape(RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall))
        .overlay(
            RoundedRectangle(cornerRadius: MuesliTheme.cornerSmall)
                .strokeBorder(MuesliTheme.surfaceBorder, lineWidth: 1)
        )
    }
}
