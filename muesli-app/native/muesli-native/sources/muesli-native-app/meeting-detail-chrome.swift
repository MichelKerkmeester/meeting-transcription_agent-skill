// ───────────────────────────────────────────────────────────────
// MODULE: Meeting Detail Chrome
// ───────────────────────────────────────────────────────────────
// The keyboard chrome of a meeting page: the slim header's meta line, the Return action the
// bottom bar names, the Command-K actions the page lists for each state, and which keys the
// page answers itself.
// MARK: - 1. IMPORTS
import Foundation
import MuesliCore

// MARK: - 2. SHORTCUTS
/// Every key a meeting page answers. None may belong to a menu item: Command-1 and Command-2
/// open Dictations and Meetings from the View menu, so the document switch takes Option-Command.
enum MeetingDetailShortcuts {
    static let notes = MuesliShortcut("1", [.command, .option])
    static let transcript = MuesliShortcut("2", [.command, .option])
    static let copy = MuesliShortcut("c", [.command, .shift])
    static let resume = MuesliShortcut("r", [.command, .shift])
    static let export = MuesliShortcut("e", .command)
    static let regenerate = MuesliShortcut("r", .command)
    static let template = MuesliShortcut("t", .command)
    static let move = MeetingsBottomEdge.moveShortcut
    static let people = MuesliShortcut("p", [.command, .shift])
    static let playPause = MuesliShortcut("p", [.command, .option])
    static let edit = MuesliShortcut("e", [.command, .option])
    static let delete = MeetingsBottomEdge.deleteShortcut
    /// Marks the moment in a live recording's notes. It shares its key with Move, which shows
    /// no key while a recording runs, so the two never meet on one page.
    static let mark = MuesliShortcut("m", [.command, .shift])
    /// The Meeting menu owns Stop; the page draws its key and leaves it to the menu.
    static let stop = MeetingsBottomEdge.stopShortcut

    /// The keys the page itself matches, which a test holds free of the app menu.
    static let pageShortcuts: [MuesliShortcut] = [
        MeetingsBottomEdge.askShortcut, MeetingsBottomEdge.actionsShortcut,
        notes, transcript, copy, resume, export, regenerate, template, move, people, playPause, edit, delete,
    ]
}

// MARK: - 3. PAGE STATE
/// What the chrome of one meeting page depends on, read once per render.
struct MeetingDetailChromeState: Equatable {
    var status: MeetingStatus
    var documentMode: MeetingDocumentMode
    var isGranolaImport = false
    var canResume = false
    var hasSavedRecording = false
    var canDelete = true
    var canSummarize = true
    var canRetranscribe = false
    var hasFolders = false
    var hasRestorableNotes = false
    var hasPendingTemplate = false
    /// A recording of this meeting is capturing now, not merely marked as recording.
    var isCapturing = false
    var isPaused = false
    var isPreparing = false
    var canRecordScreen = false
    var isSummarizing = false
    var isRetranscribing = false
    var isEditing = false

    /// The notes editor replaces the document while a meeting is live, being processed, a note
    /// or failed, so only a finished meeting has the Notes and Transcript switch.
    var showsDocument: Bool { status == .completed }
    var isLive: Bool { status == .recording }
    var isBusy: Bool { isSummarizing || isRetranscribing || isEditing }
}

// MARK: - 4. PRIMARY ACTION
/// The action Return runs and the bottom bar names. Return always copies what the page shows:
/// the transcript while the Transcript switch is on, the notes otherwise. Starting a recording
/// takes its own key, so a stray Return never resumes one.
enum MeetingDetailPrimaryAction: Equatable {
    case copyNotes
    case copyTranscript

    var label: String {
        switch self {
        case .copyNotes: return "Copy notes"
        case .copyTranscript: return "Copy transcript"
        }
    }

    var copiedToast: String {
        switch self {
        case .copyNotes: return "Copied the notes"
        case .copyTranscript: return "Copied the transcript"
        }
    }

    static func resolve(_ state: MeetingDetailChromeState) -> MeetingDetailPrimaryAction {
        state.showsDocument && state.documentMode == .transcript ? .copyTranscript : .copyNotes
    }
}

// MARK: - 5. ACTIONS
/// One command of the meeting page's action panel, without what it does: the view gives each
/// id its work, and the tests read the list for every state.
struct MeetingDetailActionItem: Equatable {
    enum ID: String, CaseIterable {
        case copy, notes, transcript, ask
        case resume, followUp, pauseRecording, stopRecording, markMoment, recordScreen, discardRecording
        case playPause, export, regenerate, regenerateWith, applyRestore, template, retranscribe, edit
        case rename, move, people, showRecording
        case delete
    }

    let id: ID
    let title: String
    let symbol: String
    var shortcut: MuesliShortcut? = nil
    var isDestructive = false
    var isEnabled = true
    var shortcutIsMenuOwned = false
    /// The action opens a second page of choices instead of running.
    var opensPage = false
}

struct MeetingDetailActionGroup: Equatable {
    let id: String
    let title: String
    let items: [MeetingDetailActionItem]
}

enum MeetingDetailActionLogic {
    /// Every action of the page for this state, in panel order: the document, the recording,
    /// the notes, the meeting's place in the library, and Delete last in coral.
    static func groups(_ state: MeetingDetailChromeState) -> [MeetingDetailActionGroup] {
        var groups: [MeetingDetailActionGroup] = []
        groups.append(MeetingDetailActionGroup(id: "document", title: "Meeting", items: documentItems(state)))
        let recording = recordingItems(state)
        if !recording.isEmpty {
            groups.append(MeetingDetailActionGroup(id: "recording", title: "Recording", items: recording))
        }
        let notes = notesItems(state)
        if !notes.isEmpty {
            groups.append(MeetingDetailActionGroup(id: "notes", title: "Notes", items: notes))
        }
        groups.append(MeetingDetailActionGroup(id: "library", title: "Organize", items: libraryItems(state)))
        groups.append(MeetingDetailActionGroup(id: "danger", title: "Delete", items: [
            MeetingDetailActionItem(id: .delete, title: "Delete meeting…", symbol: "trash",
                                    shortcut: MeetingDetailShortcuts.delete, isDestructive: true,
                                    isEnabled: state.canDelete && !state.isLive),
        ]))
        return groups
    }

    static func ids(_ state: MeetingDetailChromeState) -> [MeetingDetailActionItem.ID] {
        groups(state).flatMap(\.items).map(\.id)
    }

    private static func documentItems(_ state: MeetingDetailChromeState) -> [MeetingDetailActionItem] {
        let primary = MeetingDetailPrimaryAction.resolve(state)
        var items = [
            MeetingDetailActionItem(id: .copy, title: primary.label, symbol: "doc.on.doc",
                                    shortcut: MeetingDetailShortcuts.copy),
        ]
        if state.showsDocument {
            items.append(MeetingDetailActionItem(id: .notes, title: "Show notes", symbol: "doc.text",
                                                 shortcut: MeetingDetailShortcuts.notes,
                                                 isEnabled: !state.isEditing && state.documentMode != .notes))
            items.append(MeetingDetailActionItem(id: .transcript, title: "Show transcript", symbol: "text.quote",
                                                 shortcut: MeetingDetailShortcuts.transcript,
                                                 isEnabled: !state.isEditing && state.documentMode != .transcript))
        }
        items.append(MeetingDetailActionItem(id: .ask, title: "Ask about this meeting", symbol: "bubble.left.and.text.bubble.right",
                                             shortcut: MeetingsBottomEdge.askShortcut))
        return items
    }

    private static func recordingItems(_ state: MeetingDetailChromeState) -> [MeetingDetailActionItem] {
        var items: [MeetingDetailActionItem] = []
        if state.isLive {
            let canControl = state.isCapturing && !state.isPreparing
            items.append(MeetingDetailActionItem(id: .stopRecording, title: "Stop recording", symbol: "stop.fill",
                                                 shortcut: MeetingDetailShortcuts.stop, isEnabled: canControl,
                                                 shortcutIsMenuOwned: true))
            items.append(MeetingDetailActionItem(id: .pauseRecording,
                                                 title: state.isPaused ? "Resume recording" : "Pause recording",
                                                 symbol: state.isPaused ? "play.fill" : "pause.fill",
                                                 isEnabled: canControl))
            if !state.isPreparing {
                items.append(MeetingDetailActionItem(id: .markMoment, title: "Mark this moment", symbol: "bookmark",
                                                     shortcut: MeetingDetailShortcuts.mark))
            }
            if state.canRecordScreen {
                items.append(MeetingDetailActionItem(id: .recordScreen, title: "Record screen…", symbol: "record.circle"))
            }
            items.append(MeetingDetailActionItem(id: .discardRecording, title: "Discard recording…", symbol: "xmark",
                                                 isDestructive: true, isEnabled: canControl))
            return items
        }
        if state.canResume {
            items.append(MeetingDetailActionItem(id: .resume, title: "Resume recording", symbol: "record.circle",
                                                 shortcut: MeetingDetailShortcuts.resume, isEnabled: !state.isBusy))
            items.append(MeetingDetailActionItem(id: .followUp, title: "Start a follow-up", symbol: "arrow.turn.down.right",
                                                 isEnabled: !state.isBusy))
        }
        if state.hasSavedRecording && state.status != .processing {
            items.append(MeetingDetailActionItem(id: .playPause, title: "Play or pause recording", symbol: "playpause.fill",
                                                 shortcut: MeetingDetailShortcuts.playPause))
        }
        return items
    }

    private static func notesItems(_ state: MeetingDetailChromeState) -> [MeetingDetailActionItem] {
        guard !state.isLive else {
            return [MeetingDetailActionItem(id: .template, title: "Change template…", symbol: "square.and.pencil",
                                            shortcut: MeetingDetailShortcuts.template, isEnabled: !state.isPreparing,
                                            opensPage: true)]
        }
        guard state.status != .processing else { return [] }
        var items: [MeetingDetailActionItem] = [
            MeetingDetailActionItem(id: .export, title: "Export…", symbol: "square.and.arrow.up",
                                    shortcut: MeetingDetailShortcuts.export, isEnabled: !state.isEditing, opensPage: true),
        ]
        if state.showsDocument && !state.isGranolaImport {
            let canRun = !state.isBusy && state.canSummarize
            items.append(MeetingDetailActionItem(id: .regenerate,
                                                 title: state.hasPendingTemplate ? "Apply template" : "Regenerate notes",
                                                 symbol: "arrow.clockwise", shortcut: MeetingDetailShortcuts.regenerate,
                                                 isEnabled: canRun))
            items.append(MeetingDetailActionItem(id: .regenerateWith, title: "Regenerate with…", symbol: "sparkles",
                                                 isEnabled: !state.isSummarizing && !state.isRetranscribing,
                                                 opensPage: true))
            items.append(MeetingDetailActionItem(id: .template, title: "Change template…", symbol: "square.and.pencil",
                                                 shortcut: MeetingDetailShortcuts.template,
                                                 isEnabled: !state.isSummarizing, opensPage: true))
            if state.hasRestorableNotes && !state.isSummarizing {
                items.append(MeetingDetailActionItem(id: .applyRestore, title: "Restore previous notes",
                                                     symbol: "arrow.uturn.backward"))
            }
        }
        if state.canRetranscribe {
            items.append(MeetingDetailActionItem(id: .retranscribe, title: "Re-transcribe…", symbol: "waveform",
                                                 isEnabled: !state.isBusy, opensPage: true))
        }
        if state.showsDocument {
            items.append(MeetingDetailActionItem(id: .edit,
                                                 title: state.isEditing ? "Done editing"
                                                     : (state.documentMode == .transcript ? "Edit transcript" : "Edit notes"),
                                                 symbol: state.isEditing ? "checkmark.circle" : "pencil",
                                                 shortcut: MeetingDetailShortcuts.edit, isEnabled: !state.isRetranscribing))
        }
        return items
    }

    private static func libraryItems(_ state: MeetingDetailChromeState) -> [MeetingDetailActionItem] {
        // Mark holds Shift-Command-M while a recording takes notes, so Move shows no key there.
        var items = [
            MeetingDetailActionItem(id: .rename, title: "Rename…", symbol: "pencil.line"),
            MeetingDetailActionItem(id: .move, title: "Move to folder…", symbol: "folder",
                                    shortcut: state.isLive ? nil : MeetingDetailShortcuts.move, opensPage: true),
            MeetingDetailActionItem(id: .people, title: "Edit people…", symbol: "person.2",
                                    shortcut: MeetingDetailShortcuts.people),
        ]
        if state.hasSavedRecording && !state.isLive {
            items.append(MeetingDetailActionItem(id: .showRecording, title: "Show recording in Finder", symbol: "folder.badge.gearshape"))
        }
        return items
    }
}

// MARK: - 6. KEYS
/// What a key press on the meeting page does, given what holds the keyboard and which panel is open.
enum MeetingDetailKeyOutcome: Equatable {
    case back
    case closeChat
    case toggleChat
    case toggleActions
    case runPrimary
    case action(MuesliShortcut)
    case ignore
}

enum MeetingDetailKeyLogic {
    /// The keys a notes editor gives up: Command-J for the composer, and Mark while a recording
    /// runs, since marking the moment is done while typing.
    static func editorShortcuts(isLive: Bool) -> Set<MuesliShortcut> {
        isLive ? [MeetingsBottomEdge.askShortcut, MeetingDetailShortcuts.mark] : [MeetingsBottomEdge.askShortcut]
    }

    /// The page's answer to a routed key while no panel is open. Escape closes the composer
    /// first and goes back only when no text input holds the keyboard; Return copies only from
    /// the page itself, never from a field.
    static func outcome(
        for command: MuesliListCommand,
        focus: MuesliKeyRouting.Focus,
        chatOpen: Bool,
        canGoBack: Bool,
        editorShortcuts: Set<MuesliShortcut> = [MeetingsBottomEdge.askShortcut]
    ) -> MeetingDetailKeyOutcome {
        switch command {
        case .escape:
            if chatOpen { return .closeChat }
            return focus == .none && canGoBack ? .back : .ignore
        case .activate:
            return focus == .none ? .runPrimary : .ignore
        case .moveUp, .moveDown:
            // A document scrolls with the arrows; the page keeps no selection.
            return .ignore
        case .shortcut(let shortcut):
            if shortcut == MeetingsBottomEdge.askShortcut { return .toggleChat }
            if focus == .multiLineEditor { return editorShortcuts.contains(shortcut) ? .action(shortcut) : .ignore }
            if shortcut == MeetingsBottomEdge.actionsShortcut { return .toggleActions }
            return .action(shortcut)
        }
    }
}

// MARK: - 7. HEADER
enum MeetingDetailHeaderLogic {
    /// The header is one Raycast line: 48 points tall with a 14 point title.
    static let headerHeight: CGFloat = 48
    static let titleSize: CGFloat = 14

    /// The width the title needs on its line, so the meta line beside it starts right after it
    /// rather than at the far edge of a field that takes every free point.
    static func titleWidth(_ title: String, pointSize: CGFloat) -> CGFloat {
        let shown = title.isEmpty ? "Meeting Title" : title
        let width = (shown as NSString).size(withAttributes: [.font: AppFonts.bold(pointSize)]).width
        return width.rounded(.up) + 6
    }

    /// The crumb above the title: where the back step goes.
    static func crumb(forBackLabel label: String) -> String {
        let trimmed = label.hasPrefix("Back to ") ? String(label.dropFirst("Back to ".count)) : label
        return trimmed.isEmpty ? "Meetings" : trimmed
    }

    /// "9 Oct 2025 at 09:53 · 25 min · Avery Quinn, Jordan Vale +1": the date, the length when
    /// the meeting has one, and up to two people with a count for the rest.
    static func metaLine(
        startTime: String,
        durationSeconds: Double,
        showsDuration: Bool,
        isGranolaImport: Bool,
        people: [String],
        locale: Locale = .current,
        timeZone: TimeZone = .current
    ) -> String {
        var parts: [String] = []
        if let start = MeetingBrowserLogic.parseDate(startTime) {
            var style = Date.FormatStyle(date: .abbreviated, time: .shortened)
            style.locale = locale
            style.timeZone = timeZone
            parts.append((isGranolaImport ? "Created " : "") + start.formatted(style))
        } else {
            parts.append(MeetingBrowserLogic.formatStartTime(startTime))
        }
        if showsDuration, !isGranolaImport, let duration = MeetingsListFormatting.duration(durationSeconds) {
            parts.append(duration)
        }
        if let peopleText = peopleSummary(people) {
            parts.append(peopleText)
        }
        return parts.joined(separator: " · ")
    }

    static func peopleSummary(_ people: [String]) -> String? {
        let names = people.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !names.isEmpty else { return nil }
        let shown = names.prefix(2).joined(separator: ", ")
        return names.count > 2 ? "\(shown) +\(names.count - 2)" : shown
    }
}
