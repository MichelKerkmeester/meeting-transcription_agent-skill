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

/// A person a write makes from a typed name or removes, besides naming the label. The id is null in a
/// dry run of a create, because only the real run makes the person.
struct SpeakerPersonChange: Encodable, Equatable {
    let personID: String?
    let name: String?

    private enum CodingKeys: String, CodingKey { case personID, name }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(personID, forKey: .personID)
        try container.encode(name, forKey: .name)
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
    /// The one command that returns the label to exactly `before`, or nil when none does.
    let undo: String?
    /// Why no command undoes a write that changed something, nil when `undo` is printed or nothing changed.
    let undoNote: String?
    /// The person `--create` makes, or would make in a dry run; nil when the write makes none.
    var createdPerson: SpeakerPersonChange?
    /// The person `--remove-person` removes, or would remove in a dry run; nil when the write removes none.
    var removedPerson: SpeakerPersonChange?
    /// Notes for the envelope's warnings, never part of `data`.
    var warnings: [String] = []

    private enum CodingKeys: String, CodingKey {
        case action, meetingID, label, route, dryRun, changed, before, after, undo, undoNote, createdPerson, removedPerson
    }

    /// `undo` and `undoNote` print as null rather than going missing, so an agent reads the absence of an
    /// undo as a fact.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(action, forKey: .action)
        try container.encode(meetingID, forKey: .meetingID)
        try container.encode(label, forKey: .label)
        try container.encode(route, forKey: .route)
        try container.encode(dryRun, forKey: .dryRun)
        try container.encode(changed, forKey: .changed)
        try container.encode(before, forKey: .before)
        try container.encode(after, forKey: .after)
        try container.encode(undo, forKey: .undo)
        try container.encode(undoNote, forKey: .undoNote)
        try container.encode(createdPerson, forKey: .createdPerson)
        try container.encode(removedPerson, forKey: .removedPerson)
    }
}

/// Why no single command takes a write back. Each names what would not come back.
enum SpeakerUndoNote {
    static let suggestion = "No command restores a suggestion; run `muesli-cli speakers review run` again to propose names."
    static let automaticName = "No command restores an automatic name, because naming the person by hand locks the label as your choice and teaches from its voice."
    static let reviewBatch = "No command restores the link between this name and the review it came from, so `muesli-cli speakers review undo` would no longer remove it."
    static let otherRoute = "No single command restores a label that holds rows on more than one route."
    static let routeMove = "No single command restores the name on its own route, because this write moves it to another route."
    static let rejectionRemoved = "No command restores the rejection of that person on this label, which this write removes."
    static let rejectionUndone = "Naming the person again would also remove an earlier rejection of them on this label, so no command restores it exactly."
    static let rejectionStays = "No command removes a rejection once it is recorded."
    static let rejectedSuggestion = "No command removes a rejection once it is recorded or restores the suggestion it retracted."
    static let unplaced = "No command puts that person back among the names this meeting could not place, which this write clears."
    static let unplacedUndone = "Naming the person again would also remove them from the names this meeting could not place, so no command restores it exactly."
    static let voiceSamples = "No command restores the voice samples of this label to how they were."
    static let createdPersonKept = "The person this write creates is kept, because no command takes the rest of the write back."
    static let createdPersonDryRun = "A dry run prints no undo, because the person the write creates has no id yet; the real run prints one that also removes that person."
    static let personRemoved = "No command brings back a removed person; `--create` makes a new person with another id."
    /// Muesli keeps no copy of its database, so the only way back from a removal is a copy made before it.
    static let personRemovedBackup = personRemoved + " Muesli keeps no backup of its own: to keep a way back, copy the database "
        + "named in meta.dbPath before the real run, with Muesli quit or with `sqlite3 <db> '.backup <copy>'`."
}

// MARK: - 3AA. REMOVE A PERSON
/// The identifiers `remove-person` deletes with the person, by kind. Only a typed name's can be among them,
/// because a person with any other identifier is refused.
struct SpeakerIdentifierCount: Encodable, Equatable {
    let kind: String
    let count: Int
}

struct SpeakerRemovePersonPayload: Encodable {
    let action: String
    let dryRun: Bool
    let changed: Bool
    /// The person removed, or that a dry run would remove; the name is null when it is an address or a number.
    let removedPerson: SpeakerPersonChange
    let nameIsIdentifier: Bool
    let identifiersRemoved: [SpeakerIdentifierCount]
    /// Always null: no command brings a removed person back.
    let undo: String?
    let undoNote: String

    private enum CodingKeys: String, CodingKey {
        case action, dryRun, changed, removedPerson, nameIsIdentifier, identifiersRemoved, undo, undoNote
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(action, forKey: .action)
        try container.encode(dryRun, forKey: .dryRun)
        try container.encode(changed, forKey: .changed)
        try container.encode(removedPerson, forKey: .removedPerson)
        try container.encode(nameIsIdentifier, forKey: .nameIsIdentifier)
        try container.encode(identifiersRemoved, forKey: .identifiersRemoved)
        try container.encode(undo, forKey: .undo)
        try container.encode(undoNote, forKey: .undoNote)
    }
}

extension SpeakerCLI {
    /// Why a person a calendar names is refused: a removal would not hold, or would let the attendee back in.
    static let calendarRefusalReason = "A calendar attendee cannot be removed for good: the next calendar sync of the meeting adds the attendee "
        + "to its people again as a new person, and the hidden row the app keeps for an attendee removed from a meeting's people is what keeps them out."
    static let contactRefusalReason = "A person linked to a contact cannot be removed without losing that link: adding the contact again would make a new person."
    static let addressRefusalReason = "A person with an address cannot be removed without losing the address and where it came from."
    static let otherIdentifierRefusalReason = "A person linked to a source other than a typed name cannot be removed without losing that link."
    static let speakerUseRefusalReason = "Speaker names, suggestions, voice samples, rejections or unplaced names still point at them, "
        + "and only a person nothing points at is removed; `muesli-cli speakers show <meeting-id>` lists them per meeting."
    static let peopleMergeRefusalReason = "A people merge refers to them, and its record, kept even after an undo, needs the person."

    /// The fix for a person in meetings' people: the app's list removes them, and the command can then run again.
    static func meetingPeopleFix(_ meetingIDs: [Int64]) -> String {
        "Remove them from the people of \(meetingList(meetingIDs)) in the app first, then run the command again."
    }

    static func meetingList(_ meetingIDs: [Int64]) -> String {
        (meetingIDs.count == 1 ? "meeting " : "meetings ") + meetingIDs.map(String.init).joined(separator: ", ")
    }

    /// A refusal that names the person by id and what refers to them by kind, count and meeting, never by a
    /// stored name, address or identifier, any of which can be private.
    static func personInUse(_ check: DictationStore.PersonRemovalCheck, meanwhile: Bool) -> CLIError {
        let uses = check.uses.map { use in
            "\(use.kind.rawValue) \(use.count)" + (use.meetingIDs.isEmpty ? "" : " (\(meetingList(use.meetingIDs)))")
        }.joined(separator: ", ")
        let lead = meanwhile
            ? "Person \(check.personID) came into use while the command ran, so nothing was removed"
            : "Person \(check.personID) is still in use, so nothing was removed"
        return CLIError.invalidInput("\(lead): \(uses).", fix: removalFix(check.uses))
    }

    /// What to do, or why removing would not hold, for each kind of use the refusal names.
    static func removalFix(_ uses: [DictationStore.PersonUse]) -> String {
        let kinds = Set(uses.map(\.kind))
        var parts: [String] = []
        if let people = uses.first(where: { $0.kind == .meetingPeople }) { parts.append(meetingPeopleFix(people.meetingIDs)) }
        if !kinds.isDisjoint(with: [.calendarAttendee, .calendarIdentifier, .emailIdentifier]) { parts.append(calendarRefusalReason) }
        if kinds.contains(.contactIdentifier) { parts.append(contactRefusalReason) }
        if kinds.contains(.address) { parts.append(addressRefusalReason) }
        if kinds.contains(.otherIdentifier) { parts.append(otherIdentifierRefusalReason) }
        if !kinds.isDisjoint(with: [.appliedName, .suggestion, .voicePrint, .rejection, .unplacedName]) { parts.append(speakerUseRefusalReason) }
        if kinds.contains(.peopleMerge) { parts.append(peopleMergeRefusalReason) }
        return parts.joined(separator: " ")
    }

    /// Deletes a person nothing refers to, found by id or exact name the way the other writes find `--person`.
    /// With `dryRun` it checks and predicts and writes nothing. The store checks again inside its write
    /// transaction, so a use added after this read refuses and writes nothing. `notify` runs once, only after
    /// a person was removed. `beforeWrite` runs between the read and the write.
    static func removePerson(
        context: CLIContext,
        person: String,
        dryRun: Bool,
        notify: () -> Void,
        beforeWrite: () -> Void = {}
    ) throws -> SpeakerRemovePersonPayload {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers remove-person")
        let store = context.store
        guard !person.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw CLIError.invalidInput(
                "remove-person needs a person id or an exact name.",
                fix: "Run `muesli-cli speakers people\(context.storeArguments)` to find the id."
            )
        }
        let names = try store.personDisplayNames()
        guard let personID = try resolvePerson(person, names: names, required: true, storeArguments: context.storeArguments) else {
            throw CLIError.invalidInput("remove-person needs a person id or an exact name.")
        }
        let gone = CLIError.notFound(
            "Person \(personID) was removed while the command ran.",
            fix: "Run `muesli-cli speakers people\(context.storeArguments)` to see who is left."
        )
        let check = try store.personRemovalCheck(personID: personID)
        guard check.exists else { throw gone }
        guard check.canRemove else { throw personInUse(check, meanwhile: false) }

        let name = names[personID] ?? ""
        let nameIsIdentifier = SpeakerNameLayer.isIdentifierNotName(name)
        let payload = { (typedNames: Int) in
            SpeakerRemovePersonPayload(
                action: "remove-person",
                dryRun: dryRun,
                changed: true,
                removedPerson: SpeakerPersonChange(personID: personID, name: nameIsIdentifier ? nil : name),
                nameIsIdentifier: nameIsIdentifier,
                identifiersRemoved: typedNames > 0 ? [SpeakerIdentifierCount(kind: "typedName", count: typedNames)] : [],
                undo: nil,
                undoNote: SpeakerUndoNote.personRemovedBackup
            )
        }
        if dryRun { return payload(check.typedNameIdentifiers) }

        beforeWrite()
        let result = try store.removeUnusedPerson(personID: personID)
        guard result.exists else { throw gone }
        guard result.canRemove else { throw personInUse(result, meanwhile: true) }
        notify()
        return payload(result.typedNameIdentifiers)
    }

    static func runRemovePerson(global: GlobalOptions, person: String, dryRun: Bool) throws {
        let command = "muesli-cli speakers remove-person"
        // A dry run opens the store read-only, so it cannot write even the journal mode.
        let context = CLIContext(options: global, readOnly: dryRun)
        try ensureDatabaseAvailable(context, command: command)
        let (payload, warnings) = try mapStoreErrors(fixFor: { dryRun ? dryRunFix(for: $0) : nil }) {
            try withMigration(context, migrate: migrationPolicy(dryRun: dryRun)) {
                try SpeakerCLI.removePerson(context: context, person: person, dryRun: dryRun, notify: { SpeakerNameChanges.postAcrossProcesses() })
            }
        }
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
    }
}

extension SpeakerCLI {
    /// Writes one speaker choice the way the meeting view does. With `dryRun` it reads, predicts
    /// and writes nothing. `notify` runs once after a write that changed something. The write
    /// carries what this read saw on the label, so a name another writer set meanwhile makes it
    /// fail rather than replace that name. `beforeWrite` runs between the read and the write, and
    /// `afterWrite` between the write and the read-back. With `create`, an assign or a rename to a
    /// name nobody has makes that person; `removePerson` takes back, with a clear or a rename, the
    /// person the label holds when nothing else uses them.
    static func write(
        context: CLIContext,
        action: SpeakerWriteAction,
        meetingID: Int64,
        label labelName: String,
        person: String?,
        route requestedRoute: SpeakerAudioRoute?,
        dryRun: Bool,
        create: Bool = false,
        removePerson: String? = nil,
        notify: () -> Void,
        beforeWrite: () -> Void = {},
        afterWrite: () throws -> Void = {}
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
        // The rows the write can remove, read in full so the undo is printed only when it puts each one back.
        let rows = try store.speakerAssignments(meetingID: meetingID).filter { $0.speakerLabel == labelName }
        let prints = try store.speakerVoiceprints(meetingID: meetingID).filter { $0.speakerLabel == labelName }
        let rejections = try store.speakerRejectionRecords(meetingID: meetingID).filter { $0.speakerLabel == labelName }
        // Every entry, also of people the meeting's list hides, because confirming a person removes theirs either way.
        let unplaced = try store.speakerDroppedNamePersonIDs(meetingID: meetingID)
        let before = SpeakerLabelState(label)
        let appliedPerson = label.appliedPersonID
        let appliedRow = rows.first { $0.state == .applied && $0.personID == appliedPerson }
        let suggestion = label.suggestions.first
        let shownName: (String) -> String? = { id in
            names[id].flatMap { SpeakerNameLayer.isIdentifierNotName($0) ? nil : $0 }
        }
        let isRejected = { (personID: String, route: SpeakerAudioRoute) in
            rejections.contains { $0.personID == personID && $0.route == route }
        }
        // The label a write leaves, read from the rows it keeps the way the roster reads them, so a
        // suggestion the write does not remove shows in the prediction as it does in the read-back.
        let shownFrom = { (kept: [SpeakerAssignment]) -> SpeakerLabelState in
            if let row = kept.first(where: { $0.state == .applied }) {
                return SpeakerLabelState(personID: row.personID, name: shownName(row.personID), state: "applied", locked: row.locked, source: row.source.rawValue)
            }
            if let row = kept.first(where: { $0.state == .suggested }) {
                return SpeakerLabelState(personID: row.personID, name: shownName(row.personID), state: "suggested", locked: false, source: "voice")
            }
            return .empty
        }

        var route = requestedRoute ?? label.route
        var target: String?
        var changed = true
        var after: SpeakerLabelState
        var undo: String?
        var undoNote: String?
        let quoted = shellQuoted(labelName)
        // The name a --create turns into a new person, nil when the write names someone who exists.
        var newName: String?
        var removed: String?
        if let removePerson {
            let id = removePerson.trimmingCharacters(in: .whitespacesAndNewlines)
            // Only the person the label holds can go, so the value is matched, never echoed back.
            guard action == .clear || action == .rename, !id.isEmpty, id == appliedPerson else {
                throw CLIError.invalidInput(
                    "--remove-person must be the id of the person \(labelName) is named after.",
                    fix: "Run `muesli-cli speakers show \(meetingID)\(context.storeArguments)` to see it."
                )
            }
            guard !create else {
                throw CLIError.invalidInput("--remove-person cannot be combined with --create.", fix: "Make the two writes one after the other.")
            }
            removed = id
        }

        switch action {
        case .assign, .rename:
            let resolved = try create
                ? resolvePersonOrNew(person, names: names, storeArguments: context.storeArguments)
                : resolvePerson(person, names: names, required: true, storeArguments: context.storeArguments, offerCreate: true)
            if resolved == nil { newName = person?.trimmingCharacters(in: .whitespacesAndNewlines) }
            target = resolved
            if action == .assign, let appliedPerson {
                throw CLIError.invalidInput(
                    "\(labelName) is already named (person \(appliedPerson)).",
                    fix: "Use `muesli-cli speakers rename` to change the person, or `speakers clear` first."
                )
            }
            if action == .rename, appliedPerson == nil {
                throw CLIError.invalidInput("\(labelName) has no name to rename.", fix: "Use `muesli-cli speakers assign` to name it.")
            }
            changed = newName != nil || appliedPerson != resolved
            // Naming the person the label already has writes nothing, so the name stays on its own route.
            if !changed { route = label.route }
            if removed != nil, !changed {
                throw CLIError.invalidInput("--remove-person cannot name the person the label keeps.", fix: "Pass the person the label should name instead.")
            }
            after = SpeakerLabelState(personID: resolved, name: newName ?? resolved.flatMap(shownName), state: "applied", locked: true, source: "user")
            // A person the write makes has no rejection, unplaced-name entry or print yet.
            let personID = resolved ?? ""
            if action == .assign {
                // Clearing undoes an assign only when the label held nothing the assign removed.
                if !rows.isEmpty {
                    undoNote = SpeakerUndoNote.suggestion
                } else if isRejected(personID, route) {
                    undoNote = SpeakerUndoNote.rejectionRemoved
                } else if unplaced.contains(personID) {
                    undoNote = SpeakerUndoNote.unplaced
                } else if !prints.allSatisfy({ !$0.confirmed && ($0.route != route || $0.personID == nil) }) {
                    undoNote = SpeakerUndoNote.voiceSamples
                } else {
                    undo = "muesli-cli speakers clear \(meetingID) --label \(quoted)"
                }
            } else if let appliedRow {
                if let blocker = restoreBlocker(applied: appliedRow, rows: rows) {
                    undoNote = blocker
                } else if route != appliedRow.route {
                    undoNote = SpeakerUndoNote.routeMove
                } else if isRejected(personID, route) {
                    undoNote = SpeakerUndoNote.rejectionRemoved
                } else if isRejected(appliedRow.personID, appliedRow.route) {
                    // The undo names the first person again, which removes their rejection on this route.
                    undoNote = SpeakerUndoNote.rejectionUndone
                } else if unplaced.contains(personID) {
                    undoNote = SpeakerUndoNote.unplaced
                } else if unplaced.contains(appliedRow.personID) {
                    undoNote = SpeakerUndoNote.unplacedUndone
                } else if !prints.allSatisfy({ $0.route != route || ($0.personID == appliedRow.personID && $0.confirmed) }) {
                    undoNote = SpeakerUndoNote.voiceSamples
                } else {
                    undo = "muesli-cli speakers rename \(meetingID) --label \(quoted) --person \(shellQuoted(appliedRow.personID)) --route \(appliedRow.route.rawValue)"
                }
            } else {
                undoNote = SpeakerUndoNote.automaticName
            }
        case .clear:
            // A label with only a suggestion has no name to clear, so clearing it leaves the suggestion alone.
            changed = appliedPerson != nil
            // Clearing removes every name and the rows on its own route, so a suggestion on another route stays.
            after = shownFrom(rows.filter { $0.state != .applied && $0.route != route })
            if let appliedRow {
                if let blocker = restoreBlocker(applied: appliedRow, rows: rows) {
                    undoNote = blocker
                } else if isRejected(appliedRow.personID, appliedRow.route) {
                    undoNote = SpeakerUndoNote.rejectionUndone
                } else if unplaced.contains(appliedRow.personID) {
                    undoNote = SpeakerUndoNote.unplacedUndone
                } else if !prints.allSatisfy({
                    $0.route == appliedRow.route ? ($0.personID == appliedRow.personID && $0.confirmed) : !$0.confirmed
                }) {
                    undoNote = SpeakerUndoNote.voiceSamples
                } else {
                    // The name goes back on the route it was on, whatever route the clear named.
                    undo = "muesli-cli speakers assign \(meetingID) --label \(quoted) --person \(shellQuoted(appliedRow.personID)) --route \(appliedRow.route.rawValue)"
                }
            } else if changed {
                undoNote = SpeakerUndoNote.automaticName
            }
        case .accept:
            let chosen: String
            if let given = try resolvePerson(person, names: names, required: false, storeArguments: context.storeArguments) {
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
                // A suggestion lives on one route, so accepting it on another can only fail at the write.
                if let requestedRoute, requestedRoute != match.route {
                    throw CLIError.invalidInput(
                        "The suggestion on \(labelName) is on the \(match.route.rawValue) route, not \(requestedRoute.rawValue).",
                        fix: "Leave --route out, or pass --route \(match.route.rawValue)."
                    )
                }
                route = match.route
            } else if appliedPerson == chosen {
                changed = false
                // Accepting the name the label already has writes nothing, so the name stays on its own route.
                route = label.route
            } else {
                throw CLIError.invalidInput("\(labelName) has no suggestion for that person.", fix: "Run `muesli-cli speakers show \(meetingID)` to see the suggestions.")
            }
            after = SpeakerLabelState(personID: chosen, name: shownName(chosen), state: "applied", locked: true, source: "user")
            undoNote = SpeakerUndoNote.suggestion
        case .reject:
            let chosen: String
            if let given = try resolvePerson(person, names: names, required: false, storeArguments: context.storeArguments) {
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
            // The person's own row on the label, the name first, as an accept takes the suggestion's own route.
            // The write removes their rows on every route, so a person with any row left is always a change.
            let chosenRow = rows.first { $0.personID == chosen && $0.state == .applied } ?? rows.first { $0.personID == chosen }
            if requestedRoute == nil, let chosenRow { route = chosenRow.route }
            // A rejection is recorded per route, so one on another route leaves this route's still to make.
            let known = isRejected(chosen, route)
            changed = chosenRow != nil || !known
            // Rejecting removes only that person's rows, so another person's suggestion stays.
            after = shown ? shownFrom(rows.filter { $0.personID != chosen }) : before
            // Assigning the person again is the only way back, and only for a name stated by hand on the
            // route the rejection is recorded on, since assigning removes the rejection on its own route.
            if !shown {
                undoNote = SpeakerUndoNote.rejectionStays
            } else if before.state != "applied" {
                undoNote = SpeakerUndoNote.rejectedSuggestion
            } else if let appliedRow {
                if let blocker = restoreBlocker(applied: appliedRow, rows: rows) {
                    undoNote = blocker
                } else if route != appliedRow.route {
                    undoNote = SpeakerUndoNote.rejectionStays
                } else if isRejected(chosen, route) {
                    undoNote = SpeakerUndoNote.rejectionUndone
                } else if unplaced.contains(chosen) {
                    undoNote = SpeakerUndoNote.unplacedUndone
                } else if !prints.allSatisfy({
                    $0.route == route ? ($0.personID == chosen && $0.confirmed) : !($0.confirmed && $0.personID == chosen)
                }) {
                    undoNote = SpeakerUndoNote.voiceSamples
                } else {
                    undo = "muesli-cli speakers assign \(meetingID) --label \(quoted) --person \(shellQuoted(chosen)) --route \(route.rawValue)"
                }
            } else {
                undoNote = SpeakerUndoNote.automaticName
            }
        }

        if !changed {
            undo = nil
            undoNote = nil
        }
        if newName != nil {
            // The undo of a create also removes the person, by an id only the real run makes.
            if undo == nil {
                undoNote = undoNote.map { $0 + " " + SpeakerUndoNote.createdPersonKept }
            } else if dryRun {
                undo = nil
                undoNote = SpeakerUndoNote.createdPersonDryRun
            }
        }
        // The label's own undo, which stands again when the real run keeps the person it was to remove.
        let labelUndo = undo
        let labelUndoNote = undoNote
        if removed != nil {
            undo = nil
            // What the label change itself loses stays named, ahead of the person.
            undoNote = [labelUndoNote, SpeakerUndoNote.personRemoved].compactMap { $0 }.joined(separator: " ")
        }
        var createdID: String?
        // A person --remove-person names that the real run kept, because something else still uses them.
        var keptPerson: String?
        var warnings: [String] = []
        let payload = { (final: SpeakerLabelState, didWrite: Bool) -> SpeakerWritePayload in
            var payload = SpeakerWritePayload(
                action: action.rawValue,
                meetingID: meetingID,
                label: labelName,
                route: route.rawValue,
                dryRun: dryRun,
                changed: changed,
                before: before,
                after: final,
                undo: undo.map { $0 + (createdID.map { " --remove-person \(shellQuoted($0))" } ?? "") + context.storeArguments },
                undoNote: undoNote
            )
            payload.createdPerson = newName.map { SpeakerPersonChange(personID: createdID, name: $0) }
            payload.removedPerson = removed.flatMap { $0 == keptPerson ? nil : SpeakerPersonChange(personID: $0, name: shownName($0)) }
            payload.warnings = warnings
            return payload
        }
        // Nothing changes on a no-op, so the label after it is the label before it.
        if !changed { return payload(before, false) }
        if dryRun {
            if removed != nil { warnings.append(Self.removePersonDryRunWarning) }
            return payload(after, false)
        }

        let service = SpeakerAssignmentService(store: store, settings: { settings })
        // Source and lock too, so a name the operator confirmed for the same person meanwhile counts as changed.
        let expectation = SpeakerNameExpectation(appliedPersonID: appliedPerson, appliedSource: appliedRow?.source, appliedLocked: appliedRow?.locked)
        beforeWrite()
        do {
            // A person made or removed goes to the store directly, so it shares the transaction of the name.
            // The label was checked above with the same rule the service applies.
            switch action {
            case .assign, .rename:
                if let newName {
                    createdID = try store.confirmSpeakerAsNewPerson(meetingID: meetingID, route: route, label: labelName, name: newName, expecting: expectation)
                    after = SpeakerLabelState(personID: createdID, name: newName, state: "applied", locked: true, source: "user")
                } else if let removed {
                    let gone = try store.confirmSpeaker(meetingID: meetingID, route: route, label: labelName, personID: target!, expecting: expectation, removingPerson: removed)
                    if !gone { keptPerson = removed }
                } else {
                    try service.assign(meetingID: meetingID, route: route, label: labelName, personID: target!, expecting: expectation)
                }
            case .clear:
                if let removed {
                    let gone = try store.clearSpeakerName(meetingID: meetingID, route: route, label: labelName, expecting: expectation, removingPerson: removed)
                    if !gone { keptPerson = removed }
                } else {
                    try service.clear(meetingID: meetingID, route: route, label: labelName, expecting: expectation)
                }
            case .accept:
                try service.accept(meetingID: meetingID, route: route, label: labelName, personID: target, expecting: expectation)
            case .reject:
                try service.reject(meetingID: meetingID, route: route, label: labelName, personID: target!, expecting: expectation)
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
        } catch DictationStoreError.personNameTaken {
            throw CLIError.invalidInput(
                "A person with that name was added while the command ran, so nothing was written.",
                fix: "Run the command again: with --create it then names the label after that person."
            )
        }
        if let keptPerson {
            // Nobody was removed, so the write is only the label change and its own undo applies.
            undo = labelUndo
            undoNote = labelUndoNote
            warnings.append(Self.personKeptWarning(keptPerson))
        }
        notify()
        // The write is committed and the app told, so a read-back that fails, such as a store still busy
        // past its timeout, must not report the write as failed: the predicted label stands in, with a warning.
        do {
            try afterWrite()
            let reread = try SpeakerRoster.build(meetingID: meetingID, store: store, settings: settings)?
                .labels.first { $0.label == labelName }
            return payload(reread.map(SpeakerLabelState.init) ?? after, true)
        } catch {
            warnings.append(
                "The write was made, but the label could not be read back, so after shows the predicted label. "
                    + "Run `muesli-cli speakers show \(meetingID)\(context.storeArguments)` to see it."
            )
            return payload(after, true)
        }
    }

    static let removePersonDryRunWarning = "A dry run does not check whether anything else uses the person; the real run removes them only when nothing else does, "
        + "and otherwise keeps them, still changes the label and prints the undo of that label change."

    /// Why a write with --remove-person changed the label but kept the person. It names the id, never the stored
    /// name, which can be an address.
    static func personKeptWarning(_ personID: String) -> String {
        "Person \(personID) was kept, because something else still uses them: another meeting, another label or route of this meeting, "
            + "a voice print, a rejection, an unplaced name, an address or contact link, or a people merge. "
            + "The label was changed all the same, and the person keeps their place in this meeting's people."
    }

    /// The people with exactly this name, compared without case or accents.
    static func peopleNamed(_ text: String, names: [String: String]) -> [String] {
        names.filter { $0.value.compare(text, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }.map(\.key).sorted()
    }

    /// For --create: an id, or the one person with that name, found as `resolvePerson` finds them, or nil
    /// when nobody has the name, which the write then makes into a new person. A name several people share
    /// is refused as before, so no duplicate is made, and an address, a number, a numbered speaker label or a
    /// reserved label is never made into a name.
    /// A person whose name is an address or a number, such as a contact nobody named, is still found by it.
    /// An id that names nobody, such as one a printed undo deleted, is not found, as it is without --create.
    static func resolvePersonOrNew(_ text: String?, names: [String: String], storeArguments: String) throws -> String? {
        let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if names[trimmed] != nil { return trimmed }
        if isPersonIDShaped(trimmed) {
            throw CLIError.notFound(
                SpeakerNameLayer.isIdentifierNotName(trimmed) ? "No person has that name or address." : "No person is called \"\(trimmed)\".",
                fix: "--create takes a name, never a person id. Run `muesli-cli speakers people\(storeArguments)` to find the id."
            )
        }
        if !trimmed.isEmpty, peopleNamed(trimmed, names: names).isEmpty {
            // Nobody has the value, so only a name becomes a new person.
            guard !SpeakerNameLayer.isIdentifierNotName(trimmed) else {
                throw CLIError.invalidInput(
                    "--create takes a name, never an address or a phone number.",
                    fix: "Pass the person's name, or an id from `muesli-cli speakers people\(storeArguments)`."
                )
            }
            // Transcripts show a person's name in place of a numbered label, so a person named after a
            // label would make another speaker's lines read as theirs. A label is not private, so it is named.
            guard !SpeakerNameLayer.isGenericSpeakerLabel(trimmed),
                  !SpeakerVoiceprintMatcher.reservedLabels.contains(trimmed) else {
                throw CLIError.invalidInput(
                    "--create takes a person's name, never a speaker label such as \"\(trimmed)\".",
                    fix: "Pass the person's real name, or an id from `muesli-cli speakers people\(storeArguments)`."
                )
            }
            return nil
        }
        return try resolvePerson(text, names: names, required: true, storeArguments: storeArguments)
    }

    /// The prefixes of the ids the store gives a person and a participant: `person:` for a person, and a
    /// typed name's, a contact's, a calendar attendee's and an address's identifier.
    static let personIDPrefixes = ["person:", "manual:", "contact:", "calendar:", "email:"]

    /// Whether the text has the shape of an id rather than a name, so --create never makes it a display name.
    static func isPersonIDShaped(_ text: String) -> Bool {
        personIDPrefixes.contains { text.hasPrefix($0) }
    }

    /// An id when one matches exactly, else the one person with that name, compared without case.
    /// `offerCreate` names --create in the fix for a name nobody has, for the commands that take it.
    static func resolvePerson(_ text: String?, names: [String: String], required: Bool, storeArguments: String = "", offerCreate: Bool = false) throws -> String? {
        guard let text = text?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            if required {
                throw CLIError.invalidInput("--person is required.", fix: "Pass a person id or an exact name from `muesli-cli speakers people`.")
            }
            return nil
        }
        if names[text] != nil { return text }
        let matches = peopleNamed(text, names: names)
        // Output never carries an address or a number, so a lookup by one is not echoed back.
        let isIdentifier = SpeakerNameLayer.isIdentifierNotName(text)
        switch matches.count {
        case 1:
            return matches[0]
        case 0:
            if isIdentifier {
                throw CLIError.notFound("No person has that name or address.", fix: "Run `muesli-cli speakers people` to find the id.")
            }
            let create = offerCreate && !isPersonIDShaped(text) ? ", or pass --create to add a person with this name" : ""
            throw CLIError.notFound("No person is called \"\(text)\".", fix: "Run `muesli-cli speakers people --query \(shellQuoted(text))\(storeArguments)` to find the id\(create).")
        default:
            throw CLIError.invalidInput(
                isIdentifier
                    ? "More than one person has that name or address: \(matches.joined(separator: ", "))."
                    : "More than one person is called \"\(text)\": \(matches.joined(separator: ", ")).",
                fix: "Pass the person id instead of the name."
            )
        }
    }

    /// Why naming a person again by hand would not bring back the applied row a write removes, or nil
    /// when it would: only a name stated by hand, outside any review, alone on its label comes back whole.
    static func restoreBlocker(applied: SpeakerAssignment, rows: [SpeakerAssignment]) -> String? {
        if applied.source != .user || !applied.locked { return SpeakerUndoNote.automaticName }
        if applied.batchID != nil { return SpeakerUndoNote.reviewBatch }
        let others = rows.filter { $0.route != applied.route }
        if others.contains(where: { $0.state == .suggested }) { return SpeakerUndoNote.suggestion }
        if !others.isEmpty { return SpeakerUndoNote.otherRoute }
        return nil
    }

    /// One shell word, so a printed command runs as shown even when the text holds a space or a quote.
    static func shellQuoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

// MARK: - 3B. STORE ERRORS
extension SpeakerCLI {
    /// A store failure in a speakers command is a database error with its own exit status, never
    /// the generic usage error, so an agent can tell a busy or broken store from a wrong call.
    static func mapStoreErrors<T>(fix: String? = nil, _ body: () throws -> T) throws -> T {
        try mapStoreErrors(fixFor: { _ in fix }, body)
    }

    /// The same, with a fix chosen from the failure itself.
    static func mapStoreErrors<T>(fixFor: (Error) -> String?, _ body: () throws -> T) throws -> T {
        do {
            return try body()
        } catch let error as CLIError {
            throw error
        } catch {
            throw CLIError.databaseError(error.localizedDescription, fix: fixFor(error))
        }
    }

    static func mapStoreErrorsAsync<T>(fixFor: (Error) -> String? = { _ in nil }, _ body: () async throws -> T) async throws -> T {
        do {
            return try await body()
        } catch let error as CLIError {
            throw error
        } catch {
            throw CLIError.databaseError(error.localizedDescription, fix: fixFor(error))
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
            SpeakersAcceptCommand.self, SpeakersRejectCommand.self, SpeakersRemovePersonCommand.self,
            SpeakersReviewCommand.self,
        ]
    )

    static let usageFix = "Run `muesli-cli spec` for valid usage."

    /// The command and the store a failed speakers call names. The command is built only from known
    /// subcommand names, never from the arguments, which can hold an address given as a person or a query.
    static func failureContext(arguments: [String]) -> (command: String, context: CLIContext)? {
        guard arguments.first == "speakers" else { return nil }
        func names(_ type: ParsableCommand.Type) -> [String: ParsableCommand.Type] {
            Dictionary(type.configuration.subcommands.compactMap { sub in sub.configuration.commandName.map { ($0, sub) } }, uniquingKeysWith: { first, _ in first })
        }
        var command = "muesli-cli speakers"
        var level: ParsableCommand.Type = SpeakersCommand.self
        for word in arguments.dropFirst() {
            guard let sub = names(level)[word] else { break }
            command += " " + word
            level = sub
        }
        // The parser keeps the last value of a repeated option, so the store named is the last one given. A
        // following word that starts with a dash is the next option, which the parser refuses as a missing
        // value, so it never names a store.
        func option(_ name: String) -> String? {
            var value: String?
            for (i, arg) in arguments.enumerated() {
                if arg == name, i + 1 < arguments.count, !arguments[i + 1].hasPrefix("-") { value = arguments[i + 1] }
                if arg.hasPrefix(name + "=") { value = String(arg.dropFirst(name.count + 1)) }
            }
            return value
        }
        return (command, CLIContext(dbPath: option("--db-path"), supportDir: option("--support-dir")))
    }

    /// A failure as the speakers envelope reports it. A parse or validation error is invalid input,
    /// and its message never repeats a person, a query or an address from the arguments.
    static func failureError(_ error: Error, arguments: [String]) -> CLIError {
        if let error = error as? CLIError { return error }
        if MuesliCLI.exitCode(for: error).rawValue == ExitCode.validationFailure.rawValue {
            return .invalidInput(withoutPrivateValues(MuesliCLI.message(for: error), arguments: arguments), fix: usageFix)
        }
        return .databaseError(withoutPrivateValues(error.localizedDescription, arguments: arguments))
    }

    /// The parser quotes the values it names, so a quoted private value is replaced; a message that
    /// still holds one anywhere is dropped for a plain one rather than echoing it.
    static func withoutPrivateValues(_ message: String, arguments: [String]) -> String {
        var values: [String] = []
        // The person of remove-person is an argument rather than an option, so every word after it that is no
        // option and no store path counts as a person.
        let removing = arguments.count > 1 && arguments[0] == "speakers" && arguments[1] == "remove-person"
        for (i, arg) in arguments.enumerated() {
            for name in ["--person", "--query", "--remove-person"] {
                if arg == name, i + 1 < arguments.count { values.append(arguments[i + 1]) }
                if arg.hasPrefix(name + "=") { values.append(String(arg.dropFirst(name.count + 1))) }
            }
            if arg.contains("@") { values.append(arg) }
            if removing, i > 1, !arg.hasPrefix("-"), !["--db-path", "--support-dir"].contains(arguments[i - 1]) { values.append(arg) }
        }
        values = values.filter { !$0.isEmpty }
        var text = message
        for value in values { text = text.replacingOccurrences(of: "'\(value)'", with: "'<hidden>'") }
        if values.contains(where: { text.contains($0) }) || text.contains("@") {
            return "The arguments are not valid for this command."
        }
        return text
    }
}

struct SpeakersPeopleCommand: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "people", abstract: "List the known people and their confirmed voice samples. Read-only.")
    @OptionGroup var global: GlobalOptions
    @Option(name: .long, help: "Only people whose name starts with these letters.") var query: String = ""
    @Option(name: .long, help: "Maximum number of people to return, 1 to 100.") var limit: Int = 50

    func run() throws {
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers people")
        let (rows, warnings) = try SpeakerCLI.mapStoreErrors {
            try withMigration(context) {
                try SpeakerCLI.people(context: context, query: query, limit: limit)
            }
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
        let (payload, warnings) = try SpeakerCLI.mapStoreErrors {
            try withMigration(context) {
                try SpeakerCLI.show(context: context, meetingID: meetingID)
            }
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

    /// A dry run skips the schema upgrade, so a store too old for its reads fails until a real run upgrades it.
    static let dryRunSchemaFix = "A dry run does not upgrade the schema. Run the command once without --dry-run, or open Muesli, then try again."

    /// The schema advice fits only a store that lacks a table or a column, never a broken or busy file.
    /// The store's own reads hide SQLite's message behind a generic one and keep only the primary result
    /// code; there the plain SQL error (1) is the missing table or column, while a busy store reports 5
    /// and a file that is not a database 26.
    static func dryRunFix(for error: Error) -> String? {
        let error = error as NSError
        let message = error.localizedDescription
        let missingSchema = message.contains("no such table") || message.contains("no such column")
            || (error.domain == "MeetingChatDB" && error.code == 1)
        return missingSchema ? dryRunSchemaFix : nil
    }

    /// The part every write command shares: open the store, write or predict, tell the running app.
    static func runWrite(
        action: SpeakerWriteAction,
        global: GlobalOptions,
        meetingID: Int64,
        label: String,
        person: String?,
        route: String?,
        dryRun: Bool,
        create: Bool = false,
        removePerson: String? = nil
    ) throws {
        let command = "muesli-cli speakers \(action.rawValue)"
        // A dry run opens the store read-only, so it cannot write even the journal mode.
        let context = CLIContext(options: global, readOnly: dryRun)
        try ensureDatabaseAvailable(context, command: command)
        let parsedRoute = try parseRoute(route)
        let (payload, warnings) = try mapStoreErrors(fixFor: { dryRun ? dryRunFix(for: $0) : nil }) {
            try withMigration(context, migrate: migrationPolicy(dryRun: dryRun)) {
                try SpeakerCLI.write(
                    context: context,
                    action: action,
                    meetingID: meetingID,
                    label: label,
                    person: person,
                    route: parsedRoute,
                    dryRun: dryRun,
                    create: create,
                    removePerson: removePerson,
                    notify: { SpeakerNameChanges.postAcrossProcesses() }
                )
            }
        }
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings + payload.warnings)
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
    @Flag(name: .long, help: "When no person has this exact name, add one with it to the meeting's people, as the app does for a typed name.") var create = false
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runWrite(action: .assign, global: global, meetingID: meetingID, label: label, person: person, route: route, dryRun: dryRun, create: create)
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
    @Flag(name: .long, help: "When no person has this exact name, add one with it to the meeting's people, as the app does for a typed name.") var create = false
    @Option(name: .customLong("remove-person"), help: "Id of the person the label has now: also remove them from the meeting's people and delete them when nothing else refers to them; otherwise they are kept, the label still changes and a warning says why. Used by the undo of --create.") var removePerson: String?
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runWrite(action: .rename, global: global, meetingID: meetingID, label: label, person: person, route: route, dryRun: dryRun, create: create, removePerson: removePerson)
    }
}

struct SpeakersClearCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "clear",
        abstract: "Remove the name from a speaker label. It undoes an assign on a label that had no name or suggestion."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Meeting ID") var meetingID: Int64
    @Option(name: .long, help: "Speaker label, for example \"Speaker 1\".") var label: String
    @Option(name: .long, help: "Audio route: system, microphone or mixed. Default: the route the label has.") var route: String?
    @Option(name: .customLong("remove-person"), help: "Id of the person the label has now: also remove them from the meeting's people and delete them when nothing else refers to them; otherwise they are kept, the label still changes and a warning says why. Used by the undo of --create.") var removePerson: String?
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runWrite(action: .clear, global: global, meetingID: meetingID, label: label, person: nil, route: route, dryRun: dryRun, removePerson: removePerson)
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

struct SpeakersRemovePersonCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "remove-person",
        abstract: "Delete a person nothing refers to. Refuses, and says what still does, when anything else uses them."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Person id or exact display name from `speakers people`.") var person: String
    @Flag(name: .long, help: "Print what would be removed and write nothing.") var dryRun = false

    func run() throws {
        try SpeakerCLI.runRemovePerson(global: global, person: person, dryRun: dryRun)
    }
}
