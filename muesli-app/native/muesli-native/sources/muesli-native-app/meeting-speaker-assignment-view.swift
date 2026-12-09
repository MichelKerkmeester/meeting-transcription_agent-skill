// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Speaker Assignment View
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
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

// MARK: - 3. MEETING SPEAKER ASSIGNMENT VIEW

/// The person picker behind "Who is this…", sized as a popover that never covers the transcript.
struct MeetingSpeakerAssignmentView: View {
    let label: String
    let currentPersonID: String?
    let databaseURL: URL
    let onChoose: (String) -> Void
    let onCancel: () -> Void

    /// A person row of plain strings, because the store read happens off the main actor.
    private struct Row: Identifiable, Sendable {
        let personID: String
        let displayName: String
        var id: String { personID }
    }

    @State private var query = ""
    @State private var rows: [Row] = []
    @State private var loadFailed = false
    @State private var hasLoaded = false

    var body: some View {
        VStack(alignment: .leading, spacing: MuesliTheme.spacing12) {
            Text("Who is \(label)?")
                .font(MuesliTheme.headline())
                .foregroundStyle(MuesliTheme.textPrimary)
            TextField("Search people", text: $query)
                .textFieldStyle(.roundedBorder)
                .font(MuesliTheme.body())
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    switch Self.listState(loaded: hasLoaded, failed: loadFailed, rowCount: rows.count, query: query) {
                    case .failed:
                        Text("People could not be loaded.")
                            .font(MuesliTheme.callout())
                            .foregroundStyle(MuesliTheme.destructiveText)
                    case .loading:
                        ProgressView()
                            .controlSize(.small)
                    case .empty(let message):
                        Text(message)
                            .font(MuesliTheme.callout())
                            .foregroundStyle(MuesliTheme.textSecondary)
                    case .rows:
                        ForEach(rows) { row in
                            personButton(row)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Spacer()
                Button("Cancel", action: onCancel)
                    .buttonStyle(.muesli(.secondary))
            }
        }
        .padding(MuesliTheme.spacing16)
        .frame(width: 300)
        .frame(maxHeight: 380)
        .task(id: query) { await loadRows() }
    }

    /// What the picker list shows.
    enum ListState: Equatable {
        case failed
        case loading
        case empty(String)
        case rows
    }

    static func listState(loaded: Bool, failed: Bool, rowCount: Int, query: String) -> ListState {
        if failed { return .failed }
        guard rowCount == 0 else { return .rows }
        // The first read waits out the typing pause, so until it lands an empty list says nothing.
        guard loaded else { return .loading }
        return .empty(
            query.isEmpty
                ? "No people yet. Add people to a meeting first."
                : "No one matches that search."
        )
    }

    private func personButton(_ row: Row) -> some View {
        Button {
            onChoose(row.personID)
        } label: {
            HStack {
                Text(row.displayName)
                    .font(MuesliTheme.body())
                    .foregroundStyle(MuesliTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer()
                if row.personID == currentPersonID {
                    Image(systemName: "checkmark")
                        .foregroundStyle(MuesliTheme.accentText)
                }
            }
            .padding(.horizontal, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.muesli(.quiet))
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
        let found = try? await Task.detached(priority: .userInitiated) { () -> [Row] in
            let store = DictationStore(databaseURL: url)
            return try store.searchMeetingPeople(query: text, limit: 50).compactMap { draft -> Row? in
                guard let personID = draft.personID else { return nil }
                return Row(personID: personID, displayName: draft.displayName)
            }
        }.value
        // A newer keystroke owns the list now, so this stale answer is dropped.
        guard !Task.isCancelled else { return }
        guard let found else {
            loadFailed = true
            rows = []
            return
        }
        loadFailed = false
        rows = found
        hasLoaded = true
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
        .menuIndicator(.hidden)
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
                onCancel: { showPicker = false }
            )
        }
        .accessibilityLabel("Speaker \(model.displayName(for: label)), change name")
    }

    private var speakerLabel: some View {
        HStack(spacing: MuesliTheme.spacing4) {
            Text(model.displayName(for: label))
                .font(MuesliTheme.font(size: 10, weight: .medium))
                .foregroundStyle(MuesliTheme.textTertiary)
            if model.isVoiceName(label) {
                Image(systemName: "waveform")
                    .font(.system(size: 9))
                    .foregroundStyle(MuesliTheme.textTertiary)
                    .help("Named from a stored voice")
                    .accessibilityLabel("Named from a stored voice")
            }
        }
        // A line of 10 pt text is too small to hit, so the menu keeps a full 28 pt target.
        .frame(minHeight: 28)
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
                    Text(message)
                        .font(MuesliTheme.caption())
                        .foregroundStyle(MuesliTheme.destructiveText)
                }
            }
            .padding(.vertical, MuesliTheme.spacing8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func chip(for row: SpeakerAssignment) -> some View {
        let name = model.personNames[row.personID] ?? "a known voice"
        return HStack(spacing: MuesliTheme.spacing8) {
            Text("\(row.speakerLabel) may be \(name)")
                .font(MuesliTheme.caption())
                .foregroundStyle(MuesliTheme.accentText)
            Button {
                Task { await model.accept(label: row.speakerLabel, route: row.route, personID: row.personID) }
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.muesli(.quiet))
            .help("Use this name")
            .accessibilityLabel("Use \(name) for \(row.speakerLabel)")
            Button {
                Task { await model.reject(label: row.speakerLabel, personID: row.personID, route: row.route) }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 28, height: 28)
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
