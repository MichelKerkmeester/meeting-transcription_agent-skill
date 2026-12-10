// ───────────────────────────────────────────────────────────────
// MODULE: Speakers Command
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import ArgumentParser
import Foundation
import MuesliCore

// MARK: - 2. PAYLOADS
/// A person as the commands print one: the stored name unless it is only an address or a number,
/// which is never printed, and the count of confirmed voice samples.
struct SpeakerPersonRow: Encodable {
    let personID: String
    let displayName: String?
    let identifierOnly: Bool
    let voiceSamples: Int
}

struct SpeakerPersonRef: Encodable {
    let personID: String
    let name: String?
    let identifierOnly: Bool
}

struct SpeakerSuggestionRow: Encodable {
    let personID: String
    let name: String?
    let identifierOnly: Bool
    let score: Float?
    let confidence: String?
    let batchID: String?
}

struct SpeakerLabelRow: Encodable {
    let label: String
    let route: String
    let lineCount: Int
    let personID: String?
    let name: String?
    let nameIsIdentifier: Bool
    let source: String?
    let locked: Bool
    let hasVoiceprint: Bool
    let voiceSampleConfirmed: Bool
    let suggestions: [SpeakerSuggestionRow]
    let rejected: [SpeakerPersonRef]

    init(_ label: SpeakerRoster.Label) {
        self.label = label.label
        route = label.route.rawValue
        lineCount = label.lineCount
        personID = label.appliedPersonID
        name = label.appliedName
        nameIsIdentifier = label.appliedIdentifierOnly
        source = label.source?.rawValue
        locked = label.locked
        hasVoiceprint = label.hasVoiceprint
        voiceSampleConfirmed = label.voiceprintConfirmed
        suggestions = label.suggestions.map {
            SpeakerSuggestionRow(
                personID: $0.personID,
                name: $0.displayName,
                identifierOnly: $0.identifierOnly,
                score: $0.score,
                confidence: $0.confidence?.rawValue,
                batchID: $0.batchID
            )
        }
        rejected = label.rejected.map {
            SpeakerPersonRef(personID: $0.personID, name: $0.displayName, identifierOnly: $0.identifierOnly)
        }
    }
}

struct SpeakerShowPayload: Encodable {
    let meetingID: Int64
    let title: String
    let labels: [SpeakerLabelRow]
}

// MARK: - 3. SPEAKER CLI
/// The speaker commands as plain functions over a context, so a test runs the same code the
/// command does without a process.
enum SpeakerCLI {
    static func people(context: CLIContext, query: String, limit: Int) throws -> [SpeakerPersonRow] {
        guard (1...100).contains(limit) else {
            throw CLIError.invalidInput("--limit must be between 1 and 100.", fix: "Pass a value such as --limit 50.")
        }
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers people")
        let store = context.store
        let people = try store.searchMeetingPeople(query: query, limit: limit)
        let samples = Dictionary(
            try store.peopleWithVoices().map { ($0.personID, $0.sampleCount) },
            uniquingKeysWith: { first, _ in first }
        )
        return people.map { person in
            let id = person.personID ?? person.participantIdentifier
            let identifierOnly = SpeakerNameLayer.isIdentifierNotName(person.displayName)
            return SpeakerPersonRow(
                personID: id,
                displayName: identifierOnly ? nil : person.displayName,
                identifierOnly: identifierOnly,
                voiceSamples: samples[id] ?? 0
            )
        }
    }

    static func show(context: CLIContext, meetingID: Int64) throws -> SpeakerShowPayload {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers show")
        let settings = SpeakerIdentitySettings.load(supportDirectory: context.supportDirectory)
        guard let roster = try SpeakerRoster.build(meetingID: meetingID, store: context.store, settings: settings) else {
            throw CLIError.notFound("No meeting exists with id \(meetingID).", fix: "Run `muesli-cli meetings list` to find a valid ID.")
        }
        return SpeakerShowPayload(meetingID: roster.meetingID, title: roster.title, labels: roster.labels.map(SpeakerLabelRow.init))
    }
}

// MARK: - 3A. WRITE
enum SpeakerWriteAction: String, CaseIterable, Sendable {
    case assign
    case rename
    case clear
    case accept
    case reject
}

/// What one label shows: its applied name, or else the suggestion waiting on it.
struct SpeakerLabelState: Encodable, Equatable {
    let personID: String?
    let name: String?
    let state: String?
    let locked: Bool
    let source: String?

    static let empty = SpeakerLabelState(personID: nil, name: nil, state: nil, locked: false, source: nil)

    init(personID: String?, name: String?, state: String?, locked: Bool, source: String?) {
        self.personID = personID
        self.name = name
        self.state = state
        self.locked = locked
        self.source = source
    }

    init(_ label: SpeakerRoster.Label) {
        if let personID = label.appliedPersonID {
            self.init(personID: personID, name: label.appliedName, state: "applied", locked: label.locked, source: label.source?.rawValue)
        } else if let suggestion = label.suggestions.first {
            self.init(personID: suggestion.personID, name: suggestion.displayName, state: "suggested", locked: false, source: "voice")
        } else {
            self = .empty
        }
    }
}

struct SpeakerWritePayload: Encodable {
    let action: String
    let meetingID: Int64
    let label: String
    let route: String
    let dryRun: Bool
    let changed: Bool
    let before: SpeakerLabelState
    let after: SpeakerLabelState
    let undo: String?
}

extension SpeakerCLI {
    /// Writes one speaker choice the way the meeting view does. With `dryRun` it reads, predicts
    /// and writes nothing. `notify` runs once after a write that changed something. The write
    /// carries what this read saw on the label, so a name another writer set meanwhile makes it
    /// fail rather than replace that name. `beforeWrite` runs between the read and the write.
    static func write(
        context: CLIContext,
        action: SpeakerWriteAction,
        meetingID: Int64,
        label labelName: String,
        person: String?,
        route requestedRoute: SpeakerAudioRoute?,
        dryRun: Bool,
        notify: () -> Void,
        beforeWrite: () -> Void = {}
    ) throws -> SpeakerWritePayload {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers \(action.rawValue)")
        let store = context.store
        let settings = SpeakerIdentitySettings.load(supportDirectory: context.supportDirectory)
        guard let roster = try SpeakerRoster.build(meetingID: meetingID, store: store, settings: settings) else {
            throw CLIError.notFound("No meeting exists with id \(meetingID).", fix: "Run `muesli-cli meetings list` to find a valid ID.")
        }
        guard SpeakerNameLayer.isGenericSpeakerLabel(labelName) else {
            throw CLIError.invalidInput(
                "\"\(labelName)\" is not a speaker label that can carry a person.",
                fix: "Use a numbered label such as \"Speaker 1\" or \"Local speaker 1\"."
            )
        }
        guard let label = roster.labels.first(where: { $0.label == labelName }) else {
            let known = roster.labels.map(\.label).joined(separator: ", ")
            throw CLIError.notFound(
                "Meeting \(meetingID) has no speaker label \"\(labelName)\".",
                fix: "Labels of this meeting: \(known.isEmpty ? "none" : known). Run `muesli-cli speakers show \(meetingID)`."
            )
        }

        let names = try store.personDisplayNames()
        let before = SpeakerLabelState(label)
        let appliedPerson = label.appliedPersonID
        let suggestion = label.suggestions.first
        let shownName: (String) -> String? = { id in
            names[id].flatMap { SpeakerNameLayer.isIdentifierNotName($0) ? nil : $0 }
        }

        var route = requestedRoute ?? label.route
        var target: String?
        var changed = true
        var after: SpeakerLabelState
        var undo: String?
        let quoted = "'\(labelName)'"

        switch action {
        case .assign, .rename:
            let personID = try resolvePerson(person, names: names, required: true)!
            target = personID
            if action == .assign, let appliedPerson {
                throw CLIError.invalidInput(
                    "\(labelName) is already named (person \(appliedPerson)).",
                    fix: "Use `muesli-cli speakers rename` to change the person, or `speakers clear` first."
                )
            }
            if action == .rename, appliedPerson == nil {
                throw CLIError.invalidInput("\(labelName) has no name to rename.", fix: "Use `muesli-cli speakers assign` to name it.")
            }
            changed = appliedPerson != personID
            after = SpeakerLabelState(personID: personID, name: shownName(personID), state: "applied", locked: true, source: "user")
            undo = appliedPerson.map { "muesli-cli speakers rename \(meetingID) --label \(quoted) --person \($0)" }
                ?? "muesli-cli speakers clear \(meetingID) --label \(quoted)"
        case .clear:
            changed = before.state != nil
            after = .empty
            undo = appliedPerson.map {
                "muesli-cli speakers assign \(meetingID) --label \(quoted) --person \($0) --route \(route.rawValue)"
            }
        case .accept:
            let chosen: String
            if let given = try resolvePerson(person, names: names, required: false) {
                chosen = given
            } else if label.suggestions.count == 1, let only = suggestion {
                chosen = only.personID
            } else {
                throw CLIError.invalidInput(
                    label.suggestions.isEmpty ? "\(labelName) has no suggestion to accept." : "\(labelName) has several suggestions.",
                    fix: "Pass --person with the id from `muesli-cli speakers show \(meetingID)`."
                )
            }
            target = chosen
            if let match = label.suggestions.first(where: { $0.personID == chosen }) {
                route = requestedRoute ?? match.route
            } else if appliedPerson == chosen {
                changed = false
            } else {
                throw CLIError.invalidInput("\(labelName) has no suggestion for that person.", fix: "Run `muesli-cli speakers show \(meetingID)` to see the suggestions.")
            }
            after = SpeakerLabelState(personID: chosen, name: shownName(chosen), state: "applied", locked: true, source: "user")
            undo = "muesli-cli speakers clear \(meetingID) --label \(quoted)"
        case .reject:
            let chosen: String
            if let given = try resolvePerson(person, names: names, required: false) {
                chosen = given
            } else if label.suggestions.count == 1, let only = suggestion {
                chosen = only.personID
            } else if let appliedPerson {
                chosen = appliedPerson
            } else {
                throw CLIError.invalidInput(
                    "\(labelName) has no suggestion or name to reject.",
                    fix: "Pass --person with the id of the person it is not."
                )
            }
            target = chosen
            let shown = before.personID == chosen
            let known = label.rejected.contains { $0.personID == chosen }
            changed = shown || !known
            after = shown ? .empty : before
            // Assigning the person again is the only way back, and it is only the right way back when
            // the person was on the label. A rejection of someone else has no undo command.
            undo = shown ? "muesli-cli speakers assign \(meetingID) --label \(quoted) --person \(chosen)" : nil
        }

        if !changed { undo = nil }
        let payload = { (final: SpeakerLabelState, didWrite: Bool) in
            SpeakerWritePayload(
                action: action.rawValue,
                meetingID: meetingID,
                label: labelName,
                route: route.rawValue,
                dryRun: dryRun,
                changed: changed,
                before: before,
                after: final,
                undo: undo
            )
        }
        if dryRun || !changed { return payload(after, false) }

        let service = SpeakerAssignmentService(store: store, settings: { settings })
        let expectation = SpeakerNameExpectation(appliedPersonID: appliedPerson)
        beforeWrite()
        do {
            switch action {
            case .assign, .rename:
                try service.assign(meetingID: meetingID, route: route, label: labelName, personID: target!, expecting: expectation)
            case .clear:
                try service.clear(meetingID: meetingID, route: route, label: labelName, expecting: expectation)
            case .accept:
                try service.accept(meetingID: meetingID, route: route, label: labelName, personID: target, expecting: expectation)
            case .reject:
                try service.reject(meetingID: meetingID, route: route, label: labelName, personID: target!)
            }
        } catch let error as SpeakerAssignmentError {
            switch error {
            case .reservedLabel:
                throw CLIError.invalidInput("\(labelName) stands for a channel or a group, not a person.")
            case .noSuggestion:
                throw CLIError.invalidInput("The suggestion on \(labelName) changed while the command ran.", fix: "Run `muesli-cli speakers show \(meetingID)` and try again.")
            case .changedMeanwhile:
                throw CLIError.invalidInput(
                    "The name on \(labelName) changed while the command ran, so nothing was written.",
                    fix: "Run `muesli-cli speakers show \(meetingID)` to see the current name, then decide again."
                )
            }
        }
        notify()
        let reread = try SpeakerRoster.build(meetingID: meetingID, store: store, settings: settings)?
            .labels.first { $0.label == labelName }
        return payload(reread.map(SpeakerLabelState.init) ?? after, true)
    }

    /// An id when one matches exactly, else the one person with that name, compared without case.
    static func resolvePerson(_ text: String?, names: [String: String], required: Bool) throws -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            if required {
                throw CLIError.invalidInput("--person is required.", fix: "Pass a person id or an exact name from `muesli-cli speakers people`.")
            }
            return nil
        }
        if names[text] != nil { return text }
        let matches = names.filter { $0.value.compare(text, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }.map(\.key).sorted()
        switch matches.count {
        case 1:
            return matches[0]
        case 0:
            throw CLIError.notFound("No person is called \"\(text)\".", fix: "Run `muesli-cli speakers people --query \(text)` to find the id.")
        default:
            throw CLIError.invalidInput(
                "More than one person is called \"\(text)\": \(matches.joined(separator: ", ")).",
                fix: "Pass the person id instead of the name."
            )
        }
    }
}

// MARK: - 4. COMMANDS
struct SpeakersCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "speakers",
        abstract: "Read and name the speakers of meetings.",
        subcommands: [
            SpeakersPeopleCommand.self, SpeakersShowCommand.self,
            SpeakersAssignCommand.self, SpeakersRenameCommand.self, SpeakersClearCommand.self,
            SpeakersAcceptCommand.self, SpeakersRejectCommand.self,
            SpeakersReviewCommand.self,
        ]
    )
}

struct SpeakersPeopleCommand: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "people", abstract: "List the known people and their confirmed voice samples. Read-only.")
    @OptionGroup var global: GlobalOptions
    @Option(name: .long, help: "Only people whose name starts with these letters.") var query: String = ""
    @Option(name: .long, help: "Maximum number of people to return, 1 to 100.") var limit: Int = 50

    func run() throws {
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers people")
        let (rows, warnings) = try withMigration(context) {
            try SpeakerCLI.people(context: context, query: query, limit: limit)
        }
        emitSuccess(command: "muesli-cli speakers people", data: rows, dbPath: context.databaseURL, warnings: warnings)
    }
}

struct SpeakersShowCommand: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "show", abstract: "Show the speaker labels of one meeting with names, suggestions and confidence. Read-only.")
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Meeting ID") var meetingID: Int64

    func run() throws {
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers show")
        let (payload, warnings) = try withMigration(context) {
            try SpeakerCLI.show(context: context, meetingID: meetingID)
        }
        emitSuccess(command: "muesli-cli speakers show", data: payload, dbPath: context.databaseURL, warnings: warnings)
    }
}

// MARK: - 4A. WRITE COMMANDS
extension SpeakerCLI {
    static func parseRoute(_ text: String?) throws -> SpeakerAudioRoute? {
        guard let text else { return nil }
        guard let route = SpeakerAudioRoute(rawValue: text.lowercased()) else {
            let known = SpeakerAudioRoute.allCases.map(\.rawValue).joined(separator: ", ")
            throw CLIError.invalidInput("--route must be one of: \(known).", fix: "Leave --route out to use the route the label already has.")
        }
        return route
    }

    /// A dry run writes nothing, and the schema upgrade is a write, so a dry run skips it.
    static func migrationPolicy(dryRun: Bool) -> (CLIContext) -> [String] {
        dryRun ? { _ in [] } : migrationWarnings
    }

    /// The part every write command shares: open the store, write or predict, tell the running app.
    static func runWrite(
        action: SpeakerWriteAction,
        global: GlobalOptions,
        meetingID: Int64,
        label: String,
        person: String?,
        route: String?,
        dryRun: Bool
    ) throws {
        let command = "muesli-cli speakers \(action.rawValue)"
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: command)
        let parsedRoute = try parseRoute(route)
        let (payload, warnings) = try withMigration(context, migrate: migrationPolicy(dryRun: dryRun)) {
            try SpeakerCLI.write(
                context: context,
                action: action,
                meetingID: meetingID,
                label: label,
                person: person,
                route: parsedRoute,
                dryRun: dryRun,
                notify: { SpeakerNameChanges.postAcrossProcesses() }
            )
        }
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
    }
}

struct SpeakersAssignCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "assign",
        abstract: "Name a speaker label that has no name yet. Locks the label and teaches the voice, as the app does."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Meeting ID") var meetingID: Int64
    @Option(name: .long, help: "Speaker label, for example \"Speaker 1\".") var label: String
    @Option(name: .long, help: "Person id or exact display name from `speakers people`.") var person: String
    @Option(name: .long, help: "Audio route: system, microphone or mixed. Default: the route the label has.") var route: String?
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runWrite(action: .assign, global: global, meetingID: meetingID, label: label, person: person, route: route, dryRun: dryRun)
    }
}

struct SpeakersRenameCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "rename",
        abstract: "Change the person on a speaker label that already has a name."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Meeting ID") var meetingID: Int64
    @Option(name: .long, help: "Speaker label, for example \"Speaker 1\".") var label: String
    @Option(name: .long, help: "Person id or exact display name from `speakers people`.") var person: String
    @Option(name: .long, help: "Audio route: system, microphone or mixed. Default: the route the label has.") var route: String?
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runWrite(action: .rename, global: global, meetingID: meetingID, label: label, person: person, route: route, dryRun: dryRun)
    }
}

struct SpeakersClearCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "clear",
        abstract: "Remove the name from a speaker label. It undoes assign and rename."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Meeting ID") var meetingID: Int64
    @Option(name: .long, help: "Speaker label, for example \"Speaker 1\".") var label: String
    @Option(name: .long, help: "Audio route: system, microphone or mixed. Default: the route the label has.") var route: String?
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runWrite(action: .clear, global: global, meetingID: meetingID, label: label, person: nil, route: route, dryRun: dryRun)
    }
}

struct SpeakersAcceptCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "accept",
        abstract: "Accept the suggestion on a speaker label."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Meeting ID") var meetingID: Int64
    @Option(name: .long, help: "Speaker label, for example \"Speaker 1\".") var label: String
    @Option(name: .long, help: "Person id or exact name; needed when the label has several suggestions.") var person: String?
    @Option(name: .long, help: "Audio route: system, microphone or mixed. Default: the route of the suggestion.") var route: String?
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runWrite(action: .accept, global: global, meetingID: meetingID, label: label, person: person, route: route, dryRun: dryRun)
    }
}

struct SpeakersRejectCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "reject",
        abstract: "Say a speaker label is not a person, so the matcher stops proposing them."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Meeting ID") var meetingID: Int64
    @Option(name: .long, help: "Speaker label, for example \"Speaker 1\".") var label: String
    @Option(name: .long, help: "Person id or exact name; default is the one suggestion or the applied name.") var person: String?
    @Option(name: .long, help: "Audio route: system, microphone or mixed. Default: the route the label has.") var route: String?
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runWrite(action: .reject, global: global, meetingID: meetingID, label: label, person: person, route: route, dryRun: dryRun)
    }
}
