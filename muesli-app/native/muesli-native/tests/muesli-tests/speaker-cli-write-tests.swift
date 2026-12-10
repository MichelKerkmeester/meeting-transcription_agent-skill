// ───────────────────────────────────────────────────────────────
// MODULE: Speaker CLI Write Tests
// ───────────────────────────────────────────────────────────────
import ArgumentParser
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliCLI

@Suite("Speaker CLI write", .serialized)
struct SpeakerCLIWriteTests {
    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0
        func bump() { lock.lock(); value += 1; lock.unlock() }
        var count: Int { lock.lock(); defer { lock.unlock() }; return value }
    }

    private struct World {
        let fixture: SpeakerCLIFixture
        let meetingID: Int64
        let ada: String
        let ben: String
        var context: CLIContext {
            CLIContext(dbPath: fixture.url.path, supportDir: fixture.url.deletingLastPathComponent().path)
        }
    }

    private func world(suggest: Bool = false, transcript: String = SpeakerCLIFixture.transcript) throws -> World {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting(transcript: transcript)
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        let ben = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: fixture.basis(1))
        if suggest {
            try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: ben, score: 0.7, batchID: "batch-x")
        }
        return World(fixture: fixture, meetingID: meetingID, ada: ada, ben: ben)
    }

    @discardableResult
    private func run(
        _ world: World,
        _ action: SpeakerWriteAction,
        label: String = "Speaker 1",
        person: String? = nil,
        route: SpeakerAudioRoute? = nil,
        dryRun: Bool = false,
        create: Bool = false,
        removePerson: String? = nil,
        notify: Counter = Counter(),
        beforeWrite: @escaping () -> Void = {},
        afterWrite: @escaping () throws -> Void = {},
        context: CLIContext? = nil
    ) throws -> SpeakerWritePayload {
        try SpeakerCLI.write(
            context: context ?? world.context,
            action: action,
            meetingID: world.meetingID,
            label: label,
            person: person,
            route: route,
            dryRun: dryRun,
            create: create,
            removePerson: removePerson,
            notify: { notify.bump() },
            beforeWrite: beforeWrite,
            afterWrite: afterWrite
        )
    }

    /// Writes rows no single command creates in this order, such as a rejection or an unplaced-name
    /// entry of a person who also holds a name the operator stated, which a people merge leaves behind.
    private func execute(_ world: World, _ sql: String) {
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        #expect(sqlite3_open(world.fixture.url.path, &handle) == SQLITE_OK)
        #expect(sqlite3_exec(handle, sql, nil, nil, nil) == SQLITE_OK, "\(sql)")
    }

    private func unplace(_ world: World, _ personID: String) {
        execute(world, "INSERT INTO meeting_speaker_dropped_names (meeting_id, person_id, created_at) VALUES (\(world.meetingID), '\(personID)', 1)")
    }

    private func rejectRaw(_ world: World, _ personID: String, label: String = "Speaker 1", route: SpeakerAudioRoute = .system) {
        execute(world, "INSERT INTO meeting_speaker_rejections (meeting_id, route, speaker_label, person_id, created_at) VALUES (\(world.meetingID), '\(route.rawValue)', '\(label)', '\(personID)', 1)")
    }

    private func applied(_ world: World, label: String = "Speaker 1") throws -> SpeakerAssignment? {
        try world.fixture.store.speakerAssignments(meetingID: world.meetingID).first { $0.speakerLabel == label && $0.state == .applied }
    }

    /// A refusal is pinned to its exit status and its error code, so a wrong error class cannot pass as the right one.
    @discardableResult
    private func refused<R>(_ exitCode: Int32, _ code: String, _ body: () throws -> R) -> CLIError? {
        do {
            _ = try body()
            Issue.record("expected a refusal with exit \(exitCode), but the call succeeded")
            return nil
        } catch let error as CLIError {
            #expect(error.exitCode == exitCode, "expected exit \(exitCode), got \(error)")
            #expect(error.errorBody.code == code, "expected \(code), got \(error)")
            return error
        } catch {
            Issue.record("expected a CLIError with exit \(exitCode), got \(error)")
            return nil
        }
    }

    /// Everything a write can change on one label: the roster's view, the raw rows, the prints and the rejections.
    private struct LabelSnapshot: Equatable {
        let label: SpeakerRoster.Label?
        let rows: [SpeakerAssignment]
        let prints: [String]
        let rejections: [String]
        /// Meeting-wide, because a write on one label can remove a person's unplaced-name entry.
        let unplaced: Set<String>
    }

    private func snapshot(_ world: World, label: String = "Speaker 1") throws -> LabelSnapshot {
        let store = world.fixture.store
        let roster = try SpeakerRoster.build(meetingID: world.meetingID, store: store, settings: SpeakerIdentitySettings())
        return LabelSnapshot(
            label: roster?.labels.first { $0.label == label },
            rows: try store.speakerAssignments(meetingID: world.meetingID).filter { $0.speakerLabel == label },
            prints: try store.speakerVoiceprints(meetingID: world.meetingID).filter { $0.speakerLabel == label }
                .map { "\($0.route.rawValue)|\($0.personID ?? "-")|\($0.confirmed)" }.sorted(),
            rejections: try store.speakerRejectionRecords(meetingID: world.meetingID).filter { $0.speakerLabel == label }
                .map { "\($0.route.rawValue)|\($0.personID)" }.sorted(),
            unplaced: try store.speakerDroppedNamePersonIDs(meetingID: world.meetingID)
        )
    }

    /// Splits a printed command the way a shell does, honoring single quotes and a backslash outside them.
    private func shellWords(_ text: String) -> [String] {
        var words: [String] = []
        var current = ""
        var inWord = false
        var quoted = false
        var escaped = false
        for character in text {
            if escaped {
                current.append(character)
                escaped = false
                inWord = true
            } else if quoted {
                if character == "'" { quoted = false } else { current.append(character) }
            } else if character == "'" {
                quoted = true
                inWord = true
            } else if character == "\\" {
                escaped = true
            } else if character == " " {
                if inWord { words.append(current) }
                current = ""
                inWord = false
            } else {
                current.append(character)
                inWord = true
            }
        }
        if inWord { words.append(current) }
        return words
    }

    /// Runs a printed undo through the parser of the command it names and the code that command runs.
    @discardableResult
    private func runUndo(_ world: World, _ command: String) throws -> SpeakerWritePayload {
        let words = shellWords(command)
        guard words.count > 3, words[0] == "muesli-cli", words[1] == "speakers" else {
            throw CLIError.invalidInput("Not a speakers command: \(command)")
        }
        let arguments = Array(words.dropFirst(3))
        let action: SpeakerWriteAction
        let meetingID: Int64
        let label: String
        let person: String?
        let route: String?
        let dryRun: Bool
        let global: GlobalOptions
        var create = false
        var removePerson: String?
        switch words[2] {
        case "clear":
            let parsed = try SpeakersClearCommand.parse(arguments)
            (action, meetingID, label, person, route, dryRun, global) = (.clear, parsed.meetingID, parsed.label, nil, parsed.route, parsed.dryRun, parsed.global)
            removePerson = parsed.removePerson
        case "rename":
            let parsed = try SpeakersRenameCommand.parse(arguments)
            (action, meetingID, label, person, route, dryRun, global) = (.rename, parsed.meetingID, parsed.label, parsed.person, parsed.route, parsed.dryRun, parsed.global)
            (create, removePerson) = (parsed.create, parsed.removePerson)
        case "assign":
            let parsed = try SpeakersAssignCommand.parse(arguments)
            (action, meetingID, label, person, route, dryRun, global) = (.assign, parsed.meetingID, parsed.label, parsed.person, parsed.route, parsed.dryRun, parsed.global)
            create = parsed.create
        default:
            throw CLIError.invalidInput("An undo never runs \(words[2]): \(command)")
        }
        #expect(meetingID == world.meetingID)
        // The undo runs against the store it names, so one that names none would reach the operator's
        // library; it is refused here before it can write anything.
        guard let dbPath = global.dbPath, !dbPath.isEmpty else {
            throw CLIError.invalidInput("The undo names no store, so it would reach the default library: \(command)")
        }
        #expect(dbPath == world.fixture.url.path)
        return try SpeakerCLI.write(
            context: CLIContext(options: global),
            action: action,
            meetingID: meetingID,
            label: label,
            person: person,
            route: try SpeakerCLI.parseRoute(route),
            dryRun: dryRun,
            create: create,
            removePerson: removePerson,
            notify: {}
        )
    }

    private func voiceName(_ world: World, label: String = "Speaker 1", personID: String) throws {
        try world.fixture.store.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: world.meetingID,
                route: .system,
                speakerLabel: label,
                personID: personID,
                score: 0.9,
                source: .voice,
                state: .applied,
                locked: false
            )
        )
    }

    @Test("assign names a label, locks it, teaches from its voice and tells the other process once")
    func assignNamesALabel() throws {
        let world = try world()
        let notified = Counter()

        let payload = try run(world, .assign, person: world.ada, notify: notified)

        let row = try #require(try applied(world))
        #expect(row.personID == world.ada)
        #expect(row.locked)
        #expect(row.source == .user)
        let print = try #require(try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID).first { $0.speakerLabel == "Speaker 1" })
        #expect(print.confirmed)
        #expect(payload.changed)
        #expect(!payload.dryRun)
        #expect(payload.before.name == nil)
        #expect(payload.after.name == "Ada Synthetic")
        #expect(payload.after.locked)
        #expect(payload.after.state == "applied")
        #expect(payload.undo?.contains("speakers clear") == true)
        #expect(notified.count == 1)
    }

    @Test("assign refuses a label that already has a name, and rename refuses one that has none")
    func assignAndRenamePreconditions() throws {
        let world = try world()
        refused(4, "invalid_input") { try self.run(world, .rename, person: world.ada) }
        try run(world, .assign, person: world.ada)
        let notified = Counter()
        refused(4, "invalid_input") { try self.run(world, .assign, person: world.ben, notify: notified) }
        #expect(try applied(world)?.personID == world.ada)
        #expect(notified.count == 0)
    }

    @Test("rename moves a label to another person and prints the command that puts the first one back")
    func renameChangesThePerson() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)

        let payload = try run(world, .rename, person: "ben synthetic")

        #expect(try applied(world)?.personID == world.ben)
        #expect(payload.before.name == "Ada Synthetic")
        #expect(payload.after.name == "Ben Synthetic")
        #expect(payload.undo?.contains(world.ada) == true)
    }

    @Test("clear removes the name and the label's print stops teaching, and clearing an unnamed label changes nothing")
    func clearRemovesTheName() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)

        let payload = try run(world, .clear)

        #expect(try applied(world) == nil)
        let print = try #require(try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID).first { $0.speakerLabel == "Speaker 1" })
        #expect(!print.confirmed)
        #expect(payload.changed)
        #expect(payload.before.name == "Ada Synthetic")

        let notified = Counter()
        let again = try run(world, .clear, notify: notified)
        #expect(!again.changed)
        #expect(notified.count == 0)
    }

    @Test("clearing a label that holds only a suggestion changes nothing and keeps the suggestion")
    func clearLeavesASuggestionAlone() throws {
        let world = try world(suggest: true)
        let before = try snapshot(world, label: "Speaker 2")
        let notified = Counter()

        let payload = try run(world, .clear, label: "Speaker 2", notify: notified)

        #expect(!payload.changed)
        #expect(payload.undo == nil && payload.undoNote == nil)
        #expect(payload.after == payload.before)
        #expect(notified.count == 0)
        #expect(try snapshot(world, label: "Speaker 2") == before)
    }

    @Test("a dry run writes nothing and predicts exactly what the real run then does", arguments: SpeakerWriteAction.allCases)
    func dryRunPredictsTheRealRun(action: SpeakerWriteAction) throws {
        // A clear can name a route other than the one the name is on, and its undo still names the name's route.
        let routes: [SpeakerAudioRoute?] = action == .clear ? [nil, .microphone] : [nil]
        for route in routes {
            let dry = try world(suggest: true)
            let real = try world(suggest: true)
            let label = "Speaker 2"
            let person: String? = (action == .clear) ? nil : dry.ben
            let realPerson: String? = (action == .clear) ? nil : real.ben
            if action == .clear || action == .rename {
                try dry.fixture.store.confirmSpeaker(meetingID: dry.meetingID, route: .system, label: label, personID: dry.ada)
                try real.fixture.store.confirmSpeaker(meetingID: real.meetingID, route: .system, label: label, personID: real.ada)
            }
            // The two stores differ only in their path and the ids they gave, so a printed command is compared without them.
            func normalized(_ text: String?, _ world: World) -> String? {
                text.map {
                    $0.replacingOccurrences(of: world.fixture.url.path, with: "<store>")
                        .replacingOccurrences(of: world.ada, with: "<ada>")
                        .replacingOccurrences(of: world.ben, with: "<ben>")
                        .replacingOccurrences(of: " \(world.meetingID) --label ", with: " <meeting> --label ")
                }
            }
            let before = try dry.fixture.store.speakerAssignments(meetingID: dry.meetingID)
            let printsBefore = try dry.fixture.store.speakerVoiceprints(meetingID: dry.meetingID).map { "\($0.speakerLabel)|\($0.confirmed)|\($0.personID ?? "-")" }
            let notified = Counter()
            let what = "\(action) on route \(route?.rawValue ?? "of the label")"

            let predicted = try run(dry, action, label: label, person: person, route: route, dryRun: true, notify: notified)
            let actual = try run(real, action, label: label, person: realPerson, route: route)

            #expect(try dry.fixture.store.speakerAssignments(meetingID: dry.meetingID) == before)
            #expect(try dry.fixture.store.speakerRejectionRecords(meetingID: dry.meetingID).isEmpty)
            #expect(try dry.fixture.store.speakerVoiceprints(meetingID: dry.meetingID).map { "\($0.speakerLabel)|\($0.confirmed)|\($0.personID ?? "-")" } == printsBefore)
            if action == .clear || action == .rename {
                #expect(actual.undo != nil, "\(what) prints an undo, so its text is compared")
            }
            #expect(normalized(predicted.undo, dry) == normalized(actual.undo, real), "\(what)")
            #expect(predicted.undoNote == actual.undoNote, "\(what)")
            #expect(notified.count == 0)
            #expect(predicted.dryRun)
            #expect(predicted.changed == actual.changed, "\(what)")
            #expect(predicted.route == actual.route, "\(what)")
            #expect(predicted.before.name == actual.before.name)
            #expect(predicted.before.state == actual.before.state)
            #expect(predicted.after.state == actual.after.state, "\(what)")
            #expect(predicted.after.locked == actual.after.locked, "\(what)")
            #expect(predicted.after.name == actual.after.name, "\(what)")
            #expect(normalized(predicted.after.personID, dry) == normalized(actual.after.personID, real), "\(what)")
        }
    }

    @Test("accept turns the suggestion into a locked user name and keeps its batch, a second accept changes nothing")
    func acceptKeepsTheBatch() throws {
        let world = try world(suggest: true)

        let payload = try run(world, .accept, label: "Speaker 2")

        let row = try #require(try applied(world, label: "Speaker 2"))
        #expect(row.personID == world.ben)
        #expect(row.locked)
        #expect(row.batchID == "batch-x")
        #expect(payload.after.name == "Ben Synthetic")
        #expect(payload.after.state == "applied")

        let notified = Counter()
        let again = try run(world, .accept, label: "Speaker 2", person: world.ben, notify: notified)
        #expect(!again.changed)
        #expect(notified.count == 0)
    }

    @Test("accept names the person it was given only when that person is the suggestion")
    func acceptWrongPerson() throws {
        let world = try world(suggest: true)
        refused(4, "invalid_input") { try self.run(world, .accept, label: "Speaker 2", person: world.ada) }
        #expect(try applied(world, label: "Speaker 2") == nil)
    }

    @Test("reject retracts the suggestion and remembers the rejection, defaulting to the suggested person")
    func rejectRecordsTheRejection() throws {
        let world = try world(suggest: true)

        let payload = try run(world, .reject, label: "Speaker 2")

        let records = try world.fixture.store.speakerRejectionRecords(meetingID: world.meetingID)
        #expect(records.map(\.personID) == [world.ben])
        #expect(try world.fixture.store.speakerAssignments(meetingID: world.meetingID).isEmpty)
        #expect(payload.changed)
        // Assigning Ben would lock a name the operator never stated, and no command takes the rejection back.
        #expect(payload.undo == nil)
        #expect(payload.undoNote == SpeakerUndoNote.rejectedSuggestion)
    }

    @Test("a person is found by id or by exact name, and an unknown or ambiguous one is refused with the ids")
    func personResolution() throws {
        let world = try world()
        let twin = try world.fixture.person(in: world.meetingID, identifier: "contact:ada2", name: "Ada Synthetic")

        let ambiguous = refused(4, "invalid_input") { try self.run(world, .assign, person: "Ada Synthetic") }
        guard case .invalidInput(let message, _)? = ambiguous else {
            Issue.record("an ambiguous name must be refused as invalid input, got \(String(describing: ambiguous))")
            return
        }
        #expect(message.contains(world.ada) && message.contains(twin))
        refused(3, "not_found") { try self.run(world, .assign, person: "Nobody Synthetic") }
        _ = try run(world, .assign, person: world.ben)
        #expect(try applied(world)?.personID == world.ben)
    }

    @Test("a channel label and a label the meeting does not have are refused")
    func labelValidation() throws {
        let world = try world()
        refused(4, "invalid_input") { try self.run(world, .assign, label: "Others", person: world.ada) }
        refused(3, "not_found") { try self.run(world, .assign, label: "Speaker 9", person: world.ada) }
        refused(3, "not_found") { try SpeakerCLI.write(context: world.context, action: .assign, meetingID: 404, label: "Speaker 1", person: world.ada, route: nil, dryRun: false, notify: {}) }
        let absent = CLIContext(dbPath: world.fixture.url.path + ".absent", supportDir: nil)
        refused(5, "database_unavailable") { try SpeakerCLI.write(context: absent, action: .assign, meetingID: world.meetingID, label: "Speaker 1", person: world.ada, route: nil, dryRun: true, notify: {}) }
    }

    @Test("a printed undo, parsed and run as the command it names, returns the label exactly to how it was")
    func undoRoundTrip() throws {
        // Assign on an unnamed label without a suggestion.
        do {
            let world = try world()
            let before = try snapshot(world)
            let payload = try run(world, .assign, person: world.ada)
            #expect(payload.undo?.hasPrefix("muesli-cli speakers clear \(world.meetingID)") == true)
            #expect(payload.undoNote == nil)
            try runUndo(world, try #require(payload.undo))
            #expect(try snapshot(world) == before)
        }
        // Clear, rename and reject of a name stated by hand.
        let cases: [(SpeakerWriteAction, Bool)] = [(.clear, false), (.rename, true), (.reject, false)]
        for (action, needsOther) in cases {
            let world = try world()
            try run(world, .assign, person: world.ada)
            let before = try snapshot(world)
            #expect(before.label?.voiceprintConfirmed == true)
            let payload = try run(world, action, person: needsOther ? world.ben : (action == .reject ? world.ada : nil))
            #expect(payload.changed)
            #expect(payload.undoNote == nil, "\(action) of a user name has an exact undo")
            #expect(try snapshot(world) != before)
            try runUndo(world, try #require(payload.undo, "\(action) prints an undo"))
            #expect(try snapshot(world) == before, "the undo of \(action) restores the label")
        }
    }

    @Test("a write no command can take back exactly prints no undo and says why")
    func noUndoWhenNoneIsExact() throws {
        // Assign over a suggestion: clearing would lose the suggestion.
        do {
            let world = try world(suggest: true)
            let payload = try run(world, .assign, label: "Speaker 2", person: world.ada)
            #expect(payload.undo == nil)
            #expect(payload.undoNote == SpeakerUndoNote.suggestion)
            let json = String(decoding: try JSONEncoder().encode(payload), as: UTF8.self)
            #expect(json.contains("\"undo\":null"))
        }
        // Accept turns a suggestion into a name, and no command makes it a suggestion again.
        do {
            let world = try world(suggest: true)
            let payload = try run(world, .accept, label: "Speaker 2")
            #expect(payload.changed && payload.undo == nil)
            #expect(payload.undoNote == SpeakerUndoNote.suggestion)
        }
        // Reject of a pending suggestion.
        do {
            let world = try world(suggest: true)
            let payload = try run(world, .reject, label: "Speaker 2")
            #expect(payload.changed && payload.undo == nil)
            #expect(payload.undoNote == SpeakerUndoNote.rejectedSuggestion)
        }
        // Rename, clear and reject of an automatic name: putting it back by hand would lock it.
        let cases: [(SpeakerWriteAction, Bool)] = [(.rename, true), (.clear, false), (.reject, false)]
        for (action, needsOther) in cases {
            let world = try world()
            try voiceName(world, personID: world.ada)
            let payload = try run(world, action, person: needsOther ? world.ben : (action == .reject ? world.ada : nil))
            #expect(payload.changed)
            #expect(payload.undo == nil, "\(action) of an automatic name has no exact undo")
            #expect(payload.undoNote == SpeakerUndoNote.automaticName)
        }
        // Nothing changed, so there is nothing to undo and nothing to explain.
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            let payload = try run(world, .rename, person: world.ada)
            #expect(!payload.changed && payload.undo == nil && payload.undoNote == nil)
            let json = String(decoding: try JSONEncoder().encode(payload), as: UTF8.self)
            #expect(json.contains("\"undoNote\":null"))
        }
    }

    @Test("every write command parses its arguments and the route is checked")
    func commandsParse() throws {
        let assign = try SpeakersAssignCommand.parse(["12", "--label", "Speaker 1", "--person", "Ada Synthetic", "--route", "mixed", "--dry-run"])
        #expect(assign.meetingID == 12 && assign.label == "Speaker 1" && assign.person == "Ada Synthetic" && assign.dryRun)
        let rename = try SpeakersRenameCommand.parse(["12", "--label", "Speaker 1", "--person", "p1"])
        #expect(rename.dryRun == false && rename.route == nil)
        let clear = try SpeakersClearCommand.parse(["12", "--label", "Speaker 2"])
        #expect(clear.label == "Speaker 2")
        let accept = try SpeakersAcceptCommand.parse(["12", "--label", "Speaker 2"])
        #expect(accept.person == nil)
        let reject = try SpeakersRejectCommand.parse(["12", "--label", "Speaker 2", "--person", "p2"])
        #expect(reject.person == "p2")
        #expect(throws: (any Error).self) { try SpeakersAssignCommand.parse(["12", "--label", "Speaker 1"]) }

        #expect(try SpeakerCLI.parseRoute(nil) == nil)
        #expect(try SpeakerCLI.parseRoute("Microphone") == .microphone)
        refused(4, "invalid_input") { _ = try SpeakerCLI.parseRoute("loud") }
    }

    @Test("a name another writer set after the read is never replaced, removed or brought back")
    func changedMeanwhileIsRefused() throws {
        let world = try world()
        let service = SpeakerAssignmentService(store: world.fixture.store, settings: { SpeakerIdentitySettings() })
        let writer = { (personID: String) in
            try? service.assign(meetingID: world.meetingID, route: .system, label: "Speaker 1", personID: personID)
        }

        // The command saw an unnamed label, the app then named it Ada.
        refused(4, "invalid_input") { try self.run(world, .assign, person: world.ben, beforeWrite: { writer(world.ada) }) }
        #expect(try applied(world)?.personID == world.ada)

        // The command saw Ada, the app then renamed to Ben, so clear must not erase Ben.
        refused(4, "invalid_input") { try self.run(world, .clear, beforeWrite: { writer(world.ben) }) }
        #expect(try applied(world)?.personID == world.ben)

        // The command saw Ben, the app then cleared the label, so rename must not bring a name back.
        refused(4, "invalid_input") {
            try self.run(world, .rename, person: world.ada, beforeWrite: { try? service.clear(meetingID: world.meetingID, route: .system, label: "Speaker 1") })
        }
        #expect(try applied(world) == nil)

        // The command saw Ben's suggestion, the app then accepted it, so reject must not delete the name.
        let suggested = try self.world(suggest: true)
        let app = SpeakerAssignmentService(store: suggested.fixture.store, settings: { SpeakerIdentitySettings() })
        let notified = Counter()
        refused(4, "invalid_input") {
            try self.run(suggested, .reject, label: "Speaker 2", notify: notified, beforeWrite: {
                try? app.accept(meetingID: suggested.meetingID, route: .system, label: "Speaker 2", personID: suggested.ben)
            })
        }
        #expect(try applied(suggested, label: "Speaker 2")?.personID == suggested.ben)
        let print = try #require(try suggested.fixture.store.speakerVoiceprints(meetingID: suggested.meetingID).first { $0.speakerLabel == "Speaker 2" })
        #expect(print.confirmed && print.personID == suggested.ben)
        #expect(try suggested.fixture.store.speakerRejectionRecords(meetingID: suggested.meetingID).isEmpty)
        #expect(notified.count == 0)
    }

    @Test("rejecting someone who is not on the label prints no undo, rejecting the shown name prints one")
    func rejectUndoOnlyWhenItIsOne() throws {
        let world = try world()
        let stranger = try run(world, .reject, person: world.ada)
        #expect(stranger.changed && stranger.undo == nil)
        #expect(stranger.undoNote == SpeakerUndoNote.rejectionStays)

        try run(world, .assign, person: world.ben)
        let shown = try run(world, .reject, person: world.ben)
        #expect(shown.undo?.contains("speakers assign") == true)
    }

    @Test("the undo of a clear names the route the name was on")
    func clearUndoCarriesTheRoute() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)

        let payload = try run(world, .clear)

        #expect(payload.undo?.hasSuffix("--route system" + world.context.storeArguments) == true)
    }

    @Test("the undo of a clear on another route puts the name and its confirmed print back on the route it was on")
    func clearUndoRestoresTheNamesRoute() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)
        let before = try snapshot(world)

        let payload = try run(world, .clear, route: .microphone)
        #expect(try applied(world) == nil)
        try runUndo(world, try #require(payload.undo))

        let row = try #require(try applied(world))
        #expect(row.route == .system && row.personID == world.ada)
        let print = try #require(try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID).first { $0.speakerLabel == "Speaker 1" })
        #expect(print.route == .system && print.confirmed && print.personID == world.ada)
        #expect(try snapshot(world) == before)
    }

    @Test("accept on a route the suggestion is not on is refused by the dry run and the real run alike")
    func acceptOnAnotherRouteIsRefused() throws {
        let world = try world(suggest: true)
        for dryRun in [true, false] {
            let error = refused(4, "invalid_input") { try self.run(world, .accept, label: "Speaker 2", route: .microphone, dryRun: dryRun) }
            guard case .invalidInput(let message, let fix)? = error else { continue }
            #expect(message.contains("system"), "the refusal names the suggestion's route")
            #expect(fix?.contains("--route system") == true)
        }
        #expect(try applied(world, label: "Speaker 2") == nil)
        let accepted = try run(world, .accept, label: "Speaker 2", route: .system)
        #expect(accepted.changed && accepted.after.personID == world.ben)
    }

    @Test("a write that changes nothing reports the label as it was, an automatic name included")
    func noOpKeepsTheLabelAsItWas() throws {
        let world = try world()
        try voiceName(world, personID: world.ada)
        let stored = try snapshot(world)

        let cases: [(SpeakerWriteAction, Bool)] = [(.rename, false), (.accept, false), (.rename, true)]
        for (action, dryRun) in cases {
            let payload = try run(world, action, person: world.ada, dryRun: dryRun)
            #expect(!payload.changed)
            #expect(payload.before.source == "voice" && !payload.before.locked)
            #expect(payload.after == payload.before, "\(action) of the name already there reports the label unchanged")
        }
        #expect(try snapshot(world) == stored)
    }

    @Test("an unknown person is named in a fix that runs as shown, and an address is never echoed")
    func unknownPersonMessages() throws {
        let plain = refused(3, "not_found") { _ = try SpeakerCLI.resolvePerson("Nobody Synthetic", names: [:], required: true) }
        if case .notFound(let message, let fix)? = plain {
            #expect(message.contains("Nobody Synthetic"))
            #expect(fix?.contains("--query 'Nobody Synthetic'") == true)
        }
        let quote = refused(3, "not_found") { _ = try SpeakerCLI.resolvePerson("O'Synthetic", names: [:], required: true) }
        if case .notFound(_, let fix)? = quote {
            #expect(fix?.contains(#"--query 'O'\''Synthetic'"#) == true)
        }
        let address = "nobody@example.invalid"
        let missing = refused(3, "not_found") { _ = try SpeakerCLI.resolvePerson(address, names: [:], required: true) }
        let twins = ["p-one": address, "p-two": address]
        let ambiguous = refused(4, "invalid_input") { _ = try SpeakerCLI.resolvePerson(address, names: twins, required: true) }
        for error in [missing, ambiguous].compactMap({ $0 }) {
            let body = error.errorBody
            #expect(!body.message.contains("@") && !(body.fix ?? "").contains("@"), "no address in \(body.message)")
        }
        if case .invalidInput(let message, _)? = ambiguous {
            #expect(message.contains("p-one") && message.contains("p-two"))
        }
    }

    @Test("a dry run opens the store read-only, so a rollback-journal database keeps every byte and gains no WAL files")
    func dryRunLeavesTheFileUntouched() throws {
        let world = try world()
        let path = world.fixture.url.path
        var handle: OpaquePointer?
        #expect(sqlite3_open(path, &handle) == SQLITE_OK)
        #expect(sqlite3_exec(handle, "PRAGMA journal_mode=DELETE", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(handle)
        // No connection is open now, so a shared-memory file the switch left behind is stale and safe to drop.
        try? FileManager.default.removeItem(atPath: path + "-shm")
        #expect(!FileManager.default.fileExists(atPath: path + "-wal"))
        let bytes = try Data(contentsOf: world.fixture.url)

        let command = try SpeakersAssignCommand.parse([
            "\(world.meetingID)", "--label", "Speaker 1", "--person", world.ada, "--dry-run",
            "--db-path", path, "--support-dir", world.fixture.url.deletingLastPathComponent().path,
        ])
        try command.run()

        #expect(try Data(contentsOf: world.fixture.url) == bytes)
        #expect(!FileManager.default.fileExists(atPath: path + "-wal"))
        #expect(!FileManager.default.fileExists(atPath: path + "-shm"))
        #expect(try world.fixture.store.speakerAssignments(meetingID: world.meetingID).isEmpty)
    }

    @Test("a store failure in a dry run is a database error that says a dry run does not upgrade the schema")
    func dryRunStoreFailureIsADatabaseError() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-bare-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("muesli.db")
        var handle: OpaquePointer?
        #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
        sqlite3_close(handle)

        let command = try SpeakersAssignCommand.parse([
            "1", "--label", "Speaker 1", "--person", "p1", "--dry-run", "--db-path", url.path, "--support-dir", directory.path,
        ])
        let error = refused(6, "database_error") { try command.run() }
        #expect(error?.errorBody.code == "database_error")
        #expect(error?.errorBody.fix?.contains("A dry run does not upgrade the schema") == true)

        var db: OpaquePointer?
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement); sqlite3_close(db) }
        #expect(sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK)
        #expect(sqlite3_prepare_v2(db, "SELECT count(*) FROM sqlite_master WHERE type = 'table'", -1, &statement, nil) == SQLITE_OK)
        #expect(sqlite3_step(statement) == SQLITE_ROW)
        #expect(sqlite3_column_int(statement, 0) == 0, "the dry run made no table")
    }

    @Test("a dry run skips the schema upgrade and a real run makes it")
    func dryRunSkipsMigration() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-migration-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("muesli.db")
        var handle: OpaquePointer?
        #expect(sqlite3_open(url.path, &handle) == SQLITE_OK)
        sqlite3_close(handle)
        let context = CLIContext(dbPath: url.path, supportDir: directory.path)
        func tables() -> Int {
            var db: OpaquePointer?
            var statement: OpaquePointer?
            defer { sqlite3_finalize(statement); sqlite3_close(db) }
            guard sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK,
                  sqlite3_prepare_v2(db, "SELECT count(*) FROM sqlite_master WHERE type = 'table'", -1, &statement, nil) == SQLITE_OK,
                  sqlite3_step(statement) == SQLITE_ROW else { return -1 }
            return Int(sqlite3_column_int(statement, 0))
        }

        _ = SpeakerCLI.migrationPolicy(dryRun: true)(context)
        #expect(tables() == 0)
        _ = SpeakerCLI.migrationPolicy(dryRun: false)(context)
        #expect(tables() > 0)
    }

    @Test("a printed undo and a printed lookup name the store the write used, so running them reaches no other library")
    func printedCommandsNameTheStore() throws {
        let world = try world()
        let path = world.fixture.url.path
        let context = CLIContext(dbPath: path, supportDir: nil)

        let payload = try run(world, .assign, person: world.ada, context: context)

        let undo = try #require(payload.undo)
        #expect(undo.contains("--db-path '\(path)'"))
        #expect(!undo.contains("--support-dir"))
        try runUndo(world, undo)
        #expect(try applied(world) == nil)
        let error = refused(3, "not_found") { try self.run(world, .assign, person: "Nobody Synthetic", context: context) }
        if case .notFound(_, let fix)? = error {
            #expect(fix?.contains("--query 'Nobody Synthetic' --db-path '\(path)'") == true)
        }

        // A support directory given on the command line is repeated too, quoted as one word.
        let support = world.fixture.url.deletingLastPathComponent().appendingPathComponent("support dir's \(UUID().uuidString)").path
        let withSupport = CLIContext(dbPath: path, supportDir: support)
        let quotedSupport = SpeakerCLI.shellQuoted(support)
        let named = try run(world, .assign, person: world.ada, context: withSupport)
        let supportUndo = try #require(named.undo)
        #expect(supportUndo.hasSuffix(" --db-path '\(path)' --support-dir \(quotedSupport)"))
        #expect(SpeakerCLIFixture.shellWords(supportUndo).suffix(2) == ["--support-dir", support])
        let lookup = refused(3, "not_found") { try self.run(world, .assign, label: "Speaker 2", person: "Nobody Synthetic", context: withSupport) }
        if case .notFound(_, let fix)? = lookup {
            #expect(fix?.contains("--query 'Nobody Synthetic' --db-path '\(path)' --support-dir \(quotedSupport)") == true)
        }
    }

    @Test("a dry run against a file that is not a database fails as a database error without advice to run the real write")
    func dryRunOnABrokenFileGivesNoSchemaAdvice() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-broken-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("muesli.db")
        let bytes = Data(repeating: 0x41, count: 4096)
        try bytes.write(to: url)

        let command = try SpeakersAssignCommand.parse([
            "1", "--label", "Speaker 1", "--person", "p1", "--dry-run", "--db-path", url.path, "--support-dir", directory.path,
        ])
        let error = refused(6, "database_error") { try command.run() }
        #expect(error?.errorBody.code == "database_error")
        let fix = error?.errorBody.fix ?? ""
        #expect(!fix.contains("without --dry-run"), "a broken file is not an old schema: \(fix)")
        #expect(try Data(contentsOf: url) == bytes)
    }

    @Test("an unplaced-name entry the people page hides still blocks the undo of a write that would remove it")
    func hiddenUnplacedEntryBlocksTheUndo() throws {
        // Ada holds an automatic name on Speaker 2, so the list hides her entry, and naming her on Speaker 1 removes it.
        do {
            let world = try world()
            try voiceName(world, label: "Speaker 2", personID: world.ada)
            unplace(world, world.ada)
            #expect(try world.fixture.store.droppedSpeakerNames(meetingID: world.meetingID).isEmpty)

            let payload = try run(world, .assign, person: world.ada)

            #expect(payload.changed && payload.undo == nil)
            #expect(payload.undoNote == SpeakerUndoNote.unplaced)
            #expect(try !world.fixture.store.speakerDroppedNamePersonIDs(meetingID: world.meetingID).contains(world.ada))
        }
        // A hand-set Ada with an entry: the write keeps the entry, and the undo would name her again and remove it.
        let cases: [(SpeakerWriteAction, Bool)] = [(.clear, false), (.rename, true), (.reject, false)]
        for (action, needsOther) in cases {
            let world = try world()
            try run(world, .assign, person: world.ada)
            unplace(world, world.ada)

            let payload = try run(world, action, person: needsOther ? world.ben : (action == .reject ? world.ada : nil))

            #expect(payload.changed && payload.undo == nil, "\(action) prints no undo")
            #expect(payload.undoNote == SpeakerUndoNote.unplacedUndone, "\(action)")
            #expect(try world.fixture.store.speakerDroppedNamePersonIDs(meetingID: world.meetingID).contains(world.ada))
        }
    }

    @Test("an automatic name the operator confirmed after the read is not cleared, renamed or rejected")
    func confirmedMeanwhileIsRefused() throws {
        let cases: [(SpeakerWriteAction, Bool)] = [(.clear, false), (.rename, true), (.reject, false)]
        for (action, needsOther) in cases {
            let world = try world()
            try voiceName(world, personID: world.ada)
            let app = SpeakerAssignmentService(store: world.fixture.store, settings: { SpeakerIdentitySettings() })
            let notified = Counter()

            refused(4, "invalid_input") {
                try self.run(world, action, person: needsOther ? world.ben : (action == .reject ? world.ada : nil), notify: notified, beforeWrite: {
                    try? app.assign(meetingID: world.meetingID, route: .system, label: "Speaker 1", personID: world.ada)
                })
            }

            let row = try #require(try applied(world), "\(action) kept the confirmed name")
            #expect(row.personID == world.ada && row.source == .user && row.locked, "\(action)")
            let print = try #require(try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID).first { $0.speakerLabel == "Speaker 1" })
            #expect(print.confirmed && print.personID == world.ada, "\(action) kept the confirmed print")
            #expect(try world.fixture.store.speakerRejectionRecords(meetingID: world.meetingID).isEmpty)
            #expect(notified.count == 0)
        }
    }

    @Test("a write whose read-back fails is still reported as made, with the predicted label and a warning")
    func failedReadBackStillReportsTheWrite() throws {
        struct ReadBackFailure: Error {}
        let world = try world()
        let notified = Counter()

        let payload = try run(world, .assign, person: world.ada, notify: notified, afterWrite: { throw ReadBackFailure() })

        #expect(payload.changed && !payload.dryRun)
        #expect(payload.after.personID == world.ada && payload.after.state == "applied" && payload.after.locked)
        #expect(payload.warnings.count == 1)
        #expect(payload.warnings.first?.contains("could not be read back") == true)
        #expect(payload.undo != nil)
        #expect(try applied(world)?.personID == world.ada)
        #expect(notified.count == 1)
        #expect(try run(world, .clear).warnings.isEmpty, "a read-back that works adds no warning")
    }

    @Test("every write no command takes back exactly prints no undo and names what would not come back")
    func everyUndoBranchSaysWhy() throws {
        func expectNote(_ payload: SpeakerWritePayload, _ note: String, _ what: String) {
            #expect(payload.changed, "\(what) changed the label")
            #expect(payload.undo == nil, "\(what) prints no undo")
            #expect(payload.undoNote == note, "\(what) says why")
        }
        // A hand-set Ada on the microphone route of Speaker 1, whose print there arrived after she was named.
        func lateMicrophonePrint() throws -> World {
            let world = try world()
            try run(world, .assign, person: world.ada, route: .microphone)
            try world.fixture.voiceprint(meetingID: world.meetingID, label: "Speaker 1", route: .microphone, embedding: world.fixture.basis(2))
            return world
        }

        // Assign.
        do {
            let world = try world()
            try run(world, .reject, person: world.ada)
            expectNote(try run(world, .assign, person: world.ada), SpeakerUndoNote.rejectionRemoved, "assign over a rejection of that person")
        }
        do {
            let world = try world()
            try run(world, .assign, label: "Speaker 2", person: world.ben)
            try world.fixture.store.clearSpeakerNames(meetingID: world.meetingID)
            expectNote(try run(world, .assign, person: world.ben), SpeakerUndoNote.unplaced, "assign of an unplaced person")
        }
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            try world.fixture.store.clearSpeakerNames(meetingID: world.meetingID)
            expectNote(try run(world, .assign, person: world.ben), SpeakerUndoNote.voiceSamples, "assign over a print still confirmed")
        }
        // Rename.
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            expectNote(try run(world, .rename, person: world.ben, route: .microphone), SpeakerUndoNote.routeMove, "rename onto another route")
        }
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            try run(world, .reject, person: world.ben)
            expectNote(try run(world, .rename, person: world.ben), SpeakerUndoNote.rejectionRemoved, "rename to a rejected person")
        }
        do {
            let world = try world()
            try run(world, .assign, label: "Speaker 2", person: world.ben)
            try world.fixture.store.clearSpeakerNames(meetingID: world.meetingID)
            try run(world, .assign, person: world.ada)
            expectNote(try run(world, .rename, person: world.ben), SpeakerUndoNote.unplaced, "rename to an unplaced person")
        }
        do {
            let world = try lateMicrophonePrint()
            expectNote(try run(world, .rename, person: world.ben), SpeakerUndoNote.voiceSamples, "rename over an unconfirmed print")
        }
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            rejectRaw(world, world.ada)
            expectNote(try run(world, .rename, person: world.ben), SpeakerUndoNote.rejectionUndone, "rename of a name its person is also rejected on")
        }
        // Clear.
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            rejectRaw(world, world.ada)
            expectNote(try run(world, .clear), SpeakerUndoNote.rejectionUndone, "clear of a name its person is also rejected on")
        }
        do {
            let world = try lateMicrophonePrint()
            expectNote(try run(world, .clear), SpeakerUndoNote.voiceSamples, "clear over an unconfirmed print")
        }
        do {
            let world = try world(suggest: true)
            try run(world, .accept, label: "Speaker 2")
            expectNote(try run(world, .clear, label: "Speaker 2"), SpeakerUndoNote.reviewBatch, "clear of an accepted review name")
        }
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 1", personID: world.ben, score: 0.7, route: .microphone)
            expectNote(try run(world, .clear), SpeakerUndoNote.suggestion, "clear of a label with a suggestion on another route")
        }
        do {
            let world = try world()
            try run(world, .assign, person: world.ada, route: .microphone)
            try voiceName(world, personID: world.ben)
            expectNote(try run(world, .clear), SpeakerUndoNote.otherRoute, "clear of a label named on two routes")
        }
        // Reject.
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            expectNote(try run(world, .reject, person: world.ada, route: .microphone), SpeakerUndoNote.rejectionStays, "reject on another route")
        }
        do {
            let world = try world()
            try run(world, .assign, person: world.ada)
            rejectRaw(world, world.ada)
            expectNote(try run(world, .reject, person: world.ada), SpeakerUndoNote.rejectionUndone, "reject of a person already rejected there")
        }
        do {
            let world = try lateMicrophonePrint()
            expectNote(try run(world, .reject, person: world.ada), SpeakerUndoNote.voiceSamples, "reject over an unconfirmed print")
        }
    }

    @Test("every write command run with --dry-run leaves a rollback-journal database byte for byte as it was", arguments: SpeakerWriteAction.allCases)
    func everyCommandDryRunLeavesTheFileUntouched(action: SpeakerWriteAction) throws {
        let world = try world(suggest: true)
        let label = (action == .accept || action == .reject) ? "Speaker 2" : "Speaker 1"
        if action == .rename || action == .clear {
            try world.fixture.store.confirmSpeaker(meetingID: world.meetingID, route: .system, label: label, personID: world.ada)
        }
        let path = world.fixture.url.path
        var handle: OpaquePointer?
        #expect(sqlite3_open(path, &handle) == SQLITE_OK)
        #expect(sqlite3_exec(handle, "PRAGMA journal_mode=DELETE", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(handle)
        // No connection is open now, so a shared-memory file the switch left behind is stale and safe to drop.
        try? FileManager.default.removeItem(atPath: path + "-shm")
        let bytes = try Data(contentsOf: world.fixture.url)
        let location = ["--dry-run", "--db-path", path, "--support-dir", world.fixture.url.deletingLastPathComponent().path]
        let target = ["\(world.meetingID)", "--label", label]

        switch action {
        case .assign: try SpeakersAssignCommand.parse(target + ["--person", world.ada] + location).run()
        case .rename: try SpeakersRenameCommand.parse(target + ["--person", world.ben] + location).run()
        case .clear: try SpeakersClearCommand.parse(target + location).run()
        case .accept: try SpeakersAcceptCommand.parse(target + location).run()
        case .reject: try SpeakersRejectCommand.parse(target + location).run()
        }

        #expect(try Data(contentsOf: world.fixture.url) == bytes, "\(action) --dry-run wrote to the file")
        #expect(!FileManager.default.fileExists(atPath: path + "-wal"))
        // The same call without --dry-run really changes the label, so the dry run had something to write. A
        // second dry run cannot show this, because its own prediction is what is in question.
        let stored = try snapshot(world, label: label)
        let written = try run(world, action, label: label, person: action == .assign ? world.ada : (action == .rename ? world.ben : nil))
        #expect(written.changed, "\(action) reports the label changed")
        #expect(try snapshot(world, label: label) != stored, "\(action) without --dry-run changed the label")
    }

    @Test("accept and reject with nothing to act on are refused as invalid input")
    func acceptAndRejectWithoutATarget() throws {
        let world = try world(suggest: true)
        try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 2", personID: world.ada, score: 0.6, route: .microphone)

        let none = refused(4, "invalid_input") { try self.run(world, .accept, label: "Speaker 1") }
        let several = refused(4, "invalid_input") { try self.run(world, .accept, label: "Speaker 2") }
        let nothing = refused(4, "invalid_input") { try self.run(world, .reject, label: "Speaker 1") }

        #expect(none?.errorBody.message.contains("no suggestion to accept") == true)
        #expect(several?.errorBody.message.contains("several suggestions") == true)
        #expect(nothing?.errorBody.message.contains("no suggestion or name to reject") == true)
        #expect(try world.fixture.store.speakerRejectionRecords(meetingID: world.meetingID).isEmpty)
        #expect(try applied(world, label: "Speaker 2") == nil)
    }

    @Test("the printed undo of a label of three words runs as one label and restores it")
    func undoOfALongLabelRoundTrips() throws {
        let world = try world(transcript: SpeakerCLIFixture.transcript + "\n[10:00:05] Local speaker 1: synthetic aside")
        let label = "Local speaker 1"
        let before = try snapshot(world, label: label)

        let payload = try run(world, .assign, label: label, person: world.ada)

        let undo = try #require(payload.undo)
        #expect(undo.contains("--label 'Local speaker 1'"))
        #expect(try applied(world, label: label)?.personID == world.ada)
        let undone = try runUndo(world, undo)
        #expect(undone.label == label && undone.changed)
        #expect(try snapshot(world, label: label) == before)
    }

    @Test("a dry run of a clear or a reject predicts the suggestion the write leaves on the label, as the real run reads it back")
    func dryRunPredictsASurvivingSuggestion() throws {
        enum Setup: CaseIterable { case clearNameWithSuggestionOnAnotherRoute, rejectNameWithSuggestionOnAnotherRoute, rejectOneOfTwoSuggestions }
        for setup in Setup.allCases {
            func prepare() throws -> World {
                let world = try self.world()
                switch setup {
                case .clearNameWithSuggestionOnAnotherRoute, .rejectNameWithSuggestionOnAnotherRoute:
                    try run(world, .assign, person: world.ada)
                    try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 1", personID: world.ben, score: 0.7, route: .microphone)
                case .rejectOneOfTwoSuggestions:
                    try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 1", personID: world.ada, score: 0.8, route: .microphone)
                    try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 1", personID: world.ben, score: 0.7, route: .system)
                }
                return world
            }
            let dry = try prepare()
            let real = try prepare()
            let action: SpeakerWriteAction = setup == .clearNameWithSuggestionOnAnotherRoute ? .clear : .reject
            let predicted = try run(dry, action, person: action == .reject ? dry.ada : nil, dryRun: true)
            let actual = try run(real, action, person: action == .reject ? real.ada : nil)
            // The real run read the label back: Ben's suggestion is still on it.
            #expect(actual.after.state == "suggested" && actual.after.personID == real.ben, "\(setup)")
            #expect(predicted.before.personID == dry.ada && predicted.changed, "\(setup)")
            #expect(predicted.after.personID == dry.ben, "\(setup)")
            #expect(predicted.after.name == actual.after.name, "\(setup)")
            #expect(predicted.after.state == actual.after.state, "\(setup)")
            #expect(predicted.after.locked == actual.after.locked, "\(setup)")
            #expect(predicted.after.source == actual.after.source, "\(setup)")
            // The label that stands in when the read-back fails is the same prediction.
            let failing = try prepare()
            let fallback = try run(failing, action, person: action == .reject ? failing.ada : nil, afterWrite: { throw CLIError.databaseError("synthetic read-back failure") })
            #expect(fallback.warnings.count == 1 && fallback.after.personID == failing.ben && fallback.after.state == "suggested", "\(setup)")
        }
    }

    @Test("renaming a label to the person it already has, on another route, writes nothing and reports the route the name is on")
    func noOpRenameReportsTheNamesRoute() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)
        let stored = try snapshot(world)

        for dryRun in [true, false] {
            let payload = try run(world, .rename, person: world.ada, route: .microphone, dryRun: dryRun)
            #expect(!payload.changed)
            #expect(payload.route == SpeakerAudioRoute.system.rawValue, "dry run \(dryRun) reports the route of the name, not the one asked for")
            #expect(payload.after == payload.before)
        }
        #expect(try snapshot(world) == stored)
    }

    @Test("accepting the person a label already has, on another route, writes nothing and reports the route the name is on")
    func noOpAcceptReportsTheNamesRoute() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)
        let stored = try snapshot(world)

        for dryRun in [true, false] {
            let payload = try run(world, .accept, person: world.ada, route: .microphone, dryRun: dryRun)
            #expect(!payload.changed)
            #expect(payload.route == SpeakerAudioRoute.system.rawValue, "dry run \(dryRun) reports the route of the name, not the one asked for")
            #expect(payload.after == payload.before)
        }
        #expect(try snapshot(world) == stored)
    }

    // MARK: - A person made from a typed name

    /// Every person, every meeting participant and every person identifier, so a test sees a person made or left behind anywhere.
    private struct PeopleSnapshot: Equatable {
        let names: [String: String]
        let participants: [String]
        let identifiers: [String]
    }

    private func column(_ world: World, _ sql: String) -> [String] {
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        #expect(sqlite3_open(world.fixture.url.path, &handle) == SQLITE_OK)
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        #expect(sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, "\(sql)")
        var values: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            values.append(sqlite3_column_text(statement, 0).map { String(cString: $0) } ?? "-")
        }
        return values.sorted()
    }

    private func people(_ world: World) throws -> PeopleSnapshot {
        PeopleSnapshot(
            names: try world.fixture.store.personDisplayNames(),
            participants: column(world, "SELECT meeting_id || '|' || participant_identifier || '|' || COALESCE(person_id, '-') || '|' || source || '|' || is_suppressed FROM meeting_participants"),
            identifiers: column(world, "SELECT identifier || '|' || person_id FROM meeting_person_identifiers")
        )
    }

    @Test("assign --create makes a person from a name nobody has, as a manual participant of the meeting, and names the label after them")
    func assignCreatesAPerson() throws {
        let world = try world()
        let before = try people(world)
        let notified = Counter()

        let payload = try run(world, .assign, person: "  Cleo Synthetic ", create: true, notify: notified)

        let row = try #require(try applied(world))
        #expect(row.source == .user && row.locked)
        #expect(payload.createdPerson == SpeakerPersonChange(personID: row.personID, name: "Cleo Synthetic"))
        let after = try people(world)
        #expect(after.names.count == before.names.count + 1)
        #expect(after.names[row.personID] == "Cleo Synthetic")
        // The rows the app's add-by-name writes: one manual participant of this meeting and its identifier.
        let added = Set(after.participants).subtracting(before.participants)
        #expect(added.count == 1)
        let fields = try #require(added.first).split(separator: "|").map(String.init)
        #expect(fields.count == 5)
        #expect(fields[0] == "\(world.meetingID)" && fields[1].hasPrefix("manual:") && fields[2] == row.personID)
        #expect(fields[3] == "manual" && fields[4] == "0")
        #expect(Set(after.identifiers).subtracting(before.identifiers) == ["\(fields[1])|\(row.personID)"])
        #expect(payload.changed && payload.after.personID == row.personID && payload.after.name == "Cleo Synthetic")
        #expect(payload.removedPerson == nil)
        #expect(notified.count == 1)
    }

    @Test("rename --create moves a named label to a new person made from the name")
    func renameCreatesAPerson() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)

        let payload = try run(world, .rename, person: "Cleo Synthetic", create: true)

        let row = try #require(try applied(world))
        #expect(row.personID != world.ada && row.personID != world.ben)
        #expect(payload.createdPerson?.personID == row.personID)
        #expect(try world.fixture.store.personDisplayNames()[row.personID] == "Cleo Synthetic")
        #expect(payload.before.personID == world.ada && payload.after.name == "Cleo Synthetic")
    }

    @Test("--create with a name or an id someone already has uses that person, and a name several people share is still refused")
    func createUsesAnExistingPerson() throws {
        let world = try world()
        let before = try people(world)

        let byName = try run(world, .assign, person: "ada synthetic", create: true)
        #expect(try applied(world)?.personID == world.ada)
        #expect(byName.createdPerson == nil)
        let byID = try run(world, .rename, person: world.ben, create: true)
        #expect(try applied(world)?.personID == world.ben)
        #expect(byID.createdPerson == nil)
        #expect(try people(world) == before, "no person or participant was made")

        let twin = try world.fixture.person(in: world.meetingID, identifier: "contact:ada2", name: "Ada Synthetic")
        let withTwin = try people(world)
        let ambiguous = refused(4, "invalid_input") { try self.run(world, .rename, person: "Ada Synthetic", create: true) }
        #expect(ambiguous?.errorBody.message.contains(twin) == true)
        #expect(try people(world) == withTwin)
        #expect(try applied(world)?.personID == world.ben)
    }

    @Test("a dry run of --create reports the person it would make and writes nothing, the person included")
    func createDryRunWritesNothing() throws {
        for action in [SpeakerWriteAction.assign, .rename] {
            let world = try world()
            if action == .rename { try run(world, .assign, person: world.ada) }
            let stored = try snapshot(world)
            let before = try people(world)
            let notified = Counter()

            // The test's context is not read-only, so only the command's own logic keeps the store as it was.
            let payload = try run(world, action, person: "Cleo Synthetic", dryRun: true, create: true, notify: notified)

            #expect(payload.dryRun && payload.changed)
            #expect(payload.createdPerson == SpeakerPersonChange(personID: nil, name: "Cleo Synthetic"))
            #expect(payload.after.name == "Cleo Synthetic" && payload.after.state == "applied" && payload.after.personID == nil)
            #expect(payload.undo == nil && payload.undoNote == SpeakerUndoNote.createdPersonDryRun)
            #expect(try people(world) == before, "\(action) --create --dry-run made no person")
            #expect(try snapshot(world) == stored)
            #expect(notified.count == 0)
        }
    }

    @Test("assign --create --dry-run leaves a rollback-journal database byte for byte as it was")
    func createDryRunLeavesTheFileUntouched() throws {
        let world = try world()
        let path = world.fixture.url.path
        var handle: OpaquePointer?
        #expect(sqlite3_open(path, &handle) == SQLITE_OK)
        #expect(sqlite3_exec(handle, "PRAGMA journal_mode=DELETE", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(handle)
        try? FileManager.default.removeItem(atPath: path + "-shm")
        let bytes = try Data(contentsOf: world.fixture.url)

        try SpeakersAssignCommand.parse([
            "\(world.meetingID)", "--label", "Speaker 1", "--person", "Cleo Synthetic", "--create", "--dry-run",
            "--db-path", path, "--support-dir", world.fixture.url.deletingLastPathComponent().path,
        ]).run()

        #expect(try Data(contentsOf: world.fixture.url) == bytes)
        #expect(!FileManager.default.fileExists(atPath: path + "-wal"))
    }

    @Test("the printed undo of --create puts the label back and removes the person it made, participant and identifier included")
    func createUndoRoundTrip() throws {
        for action in [SpeakerWriteAction.assign, .rename] {
            let world = try world()
            if action == .rename { try run(world, .assign, person: world.ada) }
            let stored = try snapshot(world)
            let before = try people(world)

            let payload = try run(world, action, person: "Cleo Synthetic", create: true)

            let created = try #require(payload.createdPerson?.personID)
            let undo = try #require(payload.undo, "\(action) --create prints an undo")
            #expect(undo.contains("--remove-person \(SpeakerCLI.shellQuoted(created))"))
            #expect(payload.undoNote == nil)
            let undone = try runUndo(world, undo)
            #expect(undone.removedPerson == SpeakerPersonChange(personID: created, name: "Cleo Synthetic"))
            #expect(undone.undo == nil && undone.undoNote == SpeakerUndoNote.personRemoved)
            #expect(try snapshot(world) == stored, "the undo of \(action) --create restores the label")
            #expect(try people(world) == before, "the undo of \(action) --create removes the person and their participant")
        }
    }

    @Test("a --create no command takes back keeps the person and says so")
    func createWithoutUndoKeepsThePerson() throws {
        let world = try world(suggest: true)

        let payload = try run(world, .assign, label: "Speaker 2", person: "Cleo Synthetic", create: true)

        #expect(payload.createdPerson?.personID != nil)
        #expect(payload.undo == nil)
        #expect(payload.undoNote == SpeakerUndoNote.suggestion + " " + SpeakerUndoNote.createdPersonKept)
    }

    @Test("the undo of --create still takes the label back, but keeps a person anything else refers to, in place, and says why")
    func createUndoKeepsAPersonInUse() throws {
        // Each use is the only thing that holds the person, so each line of the store's check is pinned on its own.
        enum Use: CaseIterable {
            case otherLabel, suggestionOnOtherLabel, printOnOtherLabel, otherMeeting, rejection, unplaced, email
            case contactIdentifier, merge, mergeSpeakerRow, mergeDroppedName
        }
        for use in Use.allCases {
            let world = try world()
            let unnamed = try snapshot(world)
            let payload = try run(world, .assign, person: "Cleo Synthetic", create: true)
            let cleo = try #require(payload.createdPerson?.personID)
            let undo = try #require(payload.undo)
            switch use {
            case .otherLabel:
                try world.fixture.store.confirmSpeaker(meetingID: world.meetingID, route: .system, label: "Speaker 2", personID: cleo)
            case .otherMeeting:
                let other = try world.fixture.meeting(title: "Other synthetic meeting", startOffset: 600)
                execute(world, "INSERT INTO meeting_participants (meeting_id, participant_identifier, display_name, insertion_order, source, person_id) VALUES (\(other), 'manual:other', 'Cleo Synthetic', 0, 'manual', '\(cleo)')")
            case .rejection:
                rejectRaw(world, cleo, label: "Speaker 2")
            case .unplaced:
                unplace(world, cleo)
            case .email:
                execute(world, "INSERT INTO meeting_person_emails (person_id, email, source_identifier) VALUES ('\(cleo)', 'cleo@example.invalid', 'manual:mail')")
            case .suggestionOnOtherLabel:
                // A suggestion alone: the print of that label stays unconfirmed and names nobody.
                try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 2", personID: cleo, score: 0.7)
            case .printOnOtherLabel:
                // A print alone: no name or suggestion of that label names the person.
                execute(world, "UPDATE meeting_speaker_voiceprints SET person_id = '\(cleo)', confirmed = 0 WHERE meeting_id = \(world.meetingID) AND speaker_label = 'Speaker 2'")
            case .contactIdentifier:
                execute(world, "INSERT INTO meeting_person_identifiers (identifier, person_id) VALUES ('contact:cleo', '\(cleo)')")
            case .merge:
                execute(world, "INSERT INTO meeting_people_merges (id, target_id, source_id, target_name, source_name, created_at) VALUES ('merge-synthetic', 'person:synthetic-target', '\(cleo)', 'Target Synthetic', 'Cleo Synthetic', 1)")
            case .mergeSpeakerRow:
                execute(world, "INSERT INTO meeting_people_merge_speaker_rows (merge_id, kind, row_key, original_person_id) VALUES ('merge-synthetic', 'assignment', 'synthetic-row', '\(cleo)')")
            case .mergeDroppedName:
                execute(world, "INSERT INTO meeting_people_merge_dropped_names (merge_id, meeting_id, original_person_id, target_had_entry, created_at) VALUES ('merge-synthetic', \(world.meetingID), '\(cleo)', 0, 1)")
            }
            let held = try people(world)
            let named = try snapshot(world)

            let undone = try runUndo(world, undo)

            #expect(undone.changed, "\(use)")
            #expect(undone.removedPerson == nil, "\(use): removedPerson is null when the person stays")
            #expect(undone.warnings == [SpeakerCLI.personKeptWarning(cleo)], "\(use)")
            #expect(!undone.warnings.joined().contains("@"), "\(use)")
            let label = try snapshot(world)
            #expect(label.rows == unnamed.rows && label.prints == unnamed.prints, "\(use): the label is back to how it was")
            #expect(try people(world) == held, "\(use): the person and their place in the meeting's people stay")
            // Nobody was removed, so the clear prints its own undo under the usual rules, never the removed-person note.
            #expect(undone.undoNote != SpeakerUndoNote.personRemoved, "\(use)")
            if use == .unplaced {
                #expect(undone.undo == nil && undone.undoNote == SpeakerUndoNote.unplacedUndone)
            } else {
                let back = try #require(undone.undo, "\(use): the clear prints the command that names Cleo again")
                #expect(undone.undoNote == nil, "\(use)")
                #expect(!back.contains("--remove-person"), "\(use)")
                try runUndo(world, back)
                #expect(try snapshot(world) == named, "\(use): the printed undo names the label after Cleo again")
            }
        }
    }

    @Test("the printed undo of an assign --create clears the label and keeps the person once another label reuses them by name")
    func createUndoAfterReuseKeepsThePerson() throws {
        let world = try world()
        let first = try run(world, .assign, person: "Jane Synthetic", create: true)
        let jane = try #require(first.createdPerson?.personID)
        let undo = try #require(first.undo)
        let second = try run(world, .assign, label: "Speaker 2", person: "Jane Synthetic", create: true)
        #expect(second.createdPerson == nil && second.after.personID == jane)
        let held = try people(world)

        let undone = try runUndo(world, undo)

        #expect(undone.changed && undone.removedPerson == nil)
        #expect(undone.warnings == [SpeakerCLI.personKeptWarning(jane)])
        #expect(undone.undo == "muesli-cli speakers assign \(world.meetingID) --label 'Speaker 1' --person \(SpeakerCLI.shellQuoted(jane)) --route system\(world.context.storeArguments)")
        #expect(undone.undoNote == nil)
        #expect(try applied(world) == nil)
        #expect(try applied(world, label: "Speaker 2")?.personID == jane)
        #expect(try people(world) == held)
    }

    @Test("rename --remove-person renames the label but keeps a person who still holds a confirmed print on another route of it")
    func renameKeepsAPersonWithAPrintOnAnotherRoute() throws {
        let world = try world()
        try world.fixture.voiceprint(meetingID: world.meetingID, label: "Speaker 1", route: .microphone, embedding: world.fixture.basis(2))
        try run(world, .assign, person: world.ada, route: .system)
        let cleo = try #require(try run(world, .rename, person: "Cleo Synthetic", route: .system, create: true).createdPerson?.personID)
        // Confirming Cleo on the microphone route, as an accept there does, moves the name to that route and
        // leaves her confirmed print on the system route.
        try world.fixture.store.confirmSpeaker(meetingID: world.meetingID, route: .microphone, label: "Speaker 1", personID: cleo)
        let systemPrint = try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID)
            .first { $0.speakerLabel == "Speaker 1" && $0.route == .system }
        #expect(systemPrint?.personID == cleo && systemPrint?.confirmed == true)
        let held = try people(world)

        let notified = Counter()
        let payload = try run(world, .rename, person: world.ada, route: .microphone, removePerson: cleo, notify: notified)

        #expect(notified.count == 1)
        #expect(payload.changed && payload.removedPerson == nil)
        #expect(payload.warnings == [SpeakerCLI.personKeptWarning(cleo)])
        #expect(payload.undo == "muesli-cli speakers rename \(world.meetingID) --label 'Speaker 1' --person \(SpeakerCLI.shellQuoted(cleo)) --route microphone\(world.context.storeArguments)")
        #expect(payload.undoNote == nil)
        #expect(try applied(world)?.personID == world.ada)
        #expect(try people(world) == held, "Cleo and her place in the meeting's people stay")
    }

    @Test("clear and rename with --remove-person refuse and write nothing when the app named the label someone else meanwhile")
    func removePersonChangedMeanwhileIsRefused() throws {
        for action in [SpeakerWriteAction.clear, .rename] {
            let world = try world()
            let cleo = try #require(try run(world, .assign, person: "Cleo Synthetic", create: true).createdPerson?.personID)
            let service = SpeakerAssignmentService(store: world.fixture.store, settings: { SpeakerIdentitySettings() })
            let notified = Counter()
            var held: PeopleSnapshot?
            var stored: LabelSnapshot?

            let error = refused(4, "invalid_input") {
                try self.run(world, action, person: action == .rename ? world.ada : nil, removePerson: cleo, notify: notified, beforeWrite: {
                    try? service.assign(meetingID: world.meetingID, route: .system, label: "Speaker 1", personID: world.ben)
                    held = try? self.people(world)
                    stored = try? self.snapshot(world)
                })
            }

            #expect(error?.errorBody.message.contains("nothing was written") == true, "\(action)")
            #expect(try applied(world)?.personID == world.ben, "\(action) keeps the app's name")
            #expect(held != nil && stored != nil)
            #expect(try snapshot(world) == stored, "\(action) wrote nothing on the label")
            #expect(try people(world) == held, "\(action) removed no person or participant")
            #expect(try world.fixture.store.personDisplayNames()[cleo] == "Cleo Synthetic", "\(action) kept Cleo")
            #expect(notified.count == 0)
        }
    }

    @Test("--remove-person only removes the person on the label, never one a contact or calendar also names")
    func removePersonGuards() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)
        let stored = try snapshot(world)
        let held = try people(world)

        let refusals = Counter()
        refused(4, "invalid_input") { try self.run(world, .clear, removePerson: world.ben, notify: refusals) }
        refused(4, "invalid_input") { try self.run(world, .rename, person: world.ada, removePerson: world.ada, notify: refusals) }
        refused(4, "invalid_input") { try self.run(world, .rename, person: "Cleo Synthetic", create: true, removePerson: world.ada, notify: refusals) }
        #expect(try snapshot(world) == stored)
        #expect(try people(world) == held)
        #expect(refusals.count == 0)

        // Ada came from a contact, so removing her would lose her contact identity: the label is cleared and
        // she keeps her place in the meeting's people. The label did change, so the running app is told once.
        let notified = Counter()
        let kept = try run(world, .clear, removePerson: world.ada, notify: notified)
        #expect(notified.count == 1)
        #expect(kept.changed && kept.removedPerson == nil)
        #expect(kept.warnings == [SpeakerCLI.personKeptWarning(world.ada)])
        #expect(kept.undo?.contains("--person \(SpeakerCLI.shellQuoted(world.ada))") == true && kept.undoNote == nil)
        #expect(try applied(world) == nil)
        #expect(try people(world) == held)
    }

    @Test("a dry run of --remove-person names the person, warns that it checks no other use and writes nothing")
    func removePersonDryRun() throws {
        let world = try world()
        let cleo = try #require(try run(world, .assign, person: "Cleo Synthetic", create: true).createdPerson?.personID)
        let stored = try snapshot(world)
        let held = try people(world)

        let dry = try run(world, .clear, dryRun: true, removePerson: cleo)

        #expect(dry.removedPerson == SpeakerPersonChange(personID: cleo, name: "Cleo Synthetic"))
        #expect(dry.warnings == [SpeakerCLI.removePersonDryRunWarning])
        #expect(dry.undo == nil && dry.undoNote == SpeakerUndoNote.personRemoved)
        #expect(try snapshot(world) == stored)
        #expect(try people(world) == held)
    }

    @Test("--create refuses an address or a phone number nobody has as a name and never echoes it")
    func createRefusesAnIdentifier() throws {
        let world = try world()
        let before = try people(world)

        for value in ["cleo@example.invalid", "+31 6 1234 5678"] {
            for dryRun in [true, false] {
                let error = refused(4, "invalid_input") { try self.run(world, .assign, person: value, dryRun: dryRun, create: true) }
                let body = try #require(error?.errorBody)
                #expect(!body.message.contains(value) && !(body.fix ?? "").contains(value) && !body.message.contains("@"))
            }
        }

        #expect(try people(world) == before)
        #expect(try applied(world) == nil)
    }

    @Test("--create refuses a speaker label or a reserved label nobody has as a name, writes nothing, and still makes a person from a name")
    func createRefusesASpeakerLabel() throws {
        // The name layer shows a person's name in place of a numbered label, so a person called "Speaker 2"
        // would make every line of Speaker 1 read as another speaker's.
        for action in [SpeakerWriteAction.assign, .rename] {
            let world = try world()
            if action == .rename { try run(world, .assign, person: world.ada) }
            let stored = try snapshot(world)
            let before = try people(world)
            let notified = Counter()

            for value in ["Speaker 2", " Local speaker 3 ", "Unknown speaker", "Multiple speakers", "You"] {
                for dryRun in [true, false] {
                    let error = refused(4, "invalid_input") {
                        try self.run(world, action, person: value, dryRun: dryRun, create: true, notify: notified)
                    }
                    let body = try #require(error?.errorBody, "\(action) --create \(value)")
                    #expect(body.message.contains("speaker label"), "\(body.message)")
                    #expect(body.fix?.contains("real name") == true, "\(body.fix ?? "-")")
                }
            }

            #expect(try people(world) == before, "\(action) --create made no person from a label")
            #expect(try snapshot(world) == stored, "\(action) --create left the label as it was")
            #expect(notified.count == 0)

            let made = try run(world, action, person: "Cleo Synthetic", create: true)
            let cleo = try #require(made.createdPerson?.personID)
            #expect(try applied(world)?.personID == cleo)
            #expect(try world.fixture.store.personDisplayNames()[cleo] == "Cleo Synthetic")
        }
    }

    @Test("without --create an unknown name is still not found, and only the assign and rename fix names --create")
    func unknownNameFixNamesCreate() throws {
        let world = try world(suggest: true)
        let before = try people(world)

        for action in [SpeakerWriteAction.assign, .rename] {
            if action == .rename { try run(world, .assign, person: world.ada) }
            let error = refused(3, "not_found") { try self.run(world, action, person: "Cleo Synthetic") }
            #expect(error?.errorBody.fix?.contains("--create") == true, "\(action)")
        }
        // An address cannot be made into a person, and accept and reject have no --create.
        let address = refused(3, "not_found") { try self.run(world, .rename, person: "cleo@example.invalid") }
        #expect(address?.errorBody.fix?.contains("--create") == false)
        let reject = refused(3, "not_found") { try self.run(world, .reject, label: "Speaker 2", person: "Cleo Synthetic") }
        #expect(reject?.errorBody.fix?.contains("--create") == false)
        #expect(try people(world) == before)
    }

    @Test("a --create the write refuses, because the app named the label meanwhile, leaves no person or participant behind")
    func createFailureLeavesNothing() throws {
        let world = try world()
        let before = try people(world)
        let service = SpeakerAssignmentService(store: world.fixture.store, settings: { SpeakerIdentitySettings() })
        let notified = Counter()

        refused(4, "invalid_input") {
            try self.run(world, .assign, person: "Cleo Synthetic", create: true, notify: notified, beforeWrite: {
                try? service.assign(meetingID: world.meetingID, route: .system, label: "Speaker 1", personID: world.ada)
            })
        }

        #expect(try applied(world)?.personID == world.ada)
        #expect(try people(world) == before)
        #expect(notified.count == 0)
    }

    @Test("assign and rename parse --create, clear and rename parse --remove-person, and the spec lists both")
    func createFlagsParse() throws {
        #expect(try SpeakersAssignCommand.parse(["12", "--label", "Speaker 1", "--person", "Cleo Synthetic", "--create"]).create)
        #expect(try SpeakersAssignCommand.parse(["12", "--label", "Speaker 1", "--person", "p1"]).create == false)
        let rename = try SpeakersRenameCommand.parse(["12", "--label", "Speaker 1", "--person", "p1", "--create", "--remove-person", "p0"])
        #expect(rename.create && rename.removePerson == "p0")
        #expect(try SpeakersClearCommand.parse(["12", "--label", "Speaker 1", "--remove-person", "p0"]).removePerson == "p0")

        let specs = MuesliCLI.specPayload().commands
        let usage = { (name: String) in specs.first { $0.name == name }?.usage ?? "" }
        #expect(usage("speakers assign").contains("[--create]"))
        #expect(usage("speakers rename").contains("[--create]") && usage("speakers rename").contains("[--remove-person <person-id>]"))
        #expect(usage("speakers clear").contains("[--remove-person <person-id>]"))
    }

    @Test("the write payload prints createdPerson and removedPerson, as null when the write makes or removes no person")
    func personChangeKeysPrint() throws {
        let world = try world()
        let plain = try run(world, .assign, person: world.ada)
        let created = try run(world, .rename, person: "Cleo Synthetic", create: true)
        func json(_ payload: SpeakerWritePayload) throws -> [String: Any] {
            try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(payload)) as? [String: Any])
        }

        #expect(try json(plain)["createdPerson"] is NSNull)
        #expect(try json(plain)["removedPerson"] is NSNull)
        let person = try #require(try json(created)["createdPerson"] as? [String: Any])
        #expect(person["name"] as? String == "Cleo Synthetic")
        #expect(person["personID"] as? String == created.createdPerson?.personID)
    }

    @Test("--create checks the name again inside the write, so a same-named person the app added meanwhile is never duplicated")
    func createRechecksTheNameInTheWrite() throws {
        let world = try world()
        let notified = Counter()
        var added: String?
        var held: PeopleSnapshot?

        // Accents and case differ, which SQLite's NOCASE would not see as the same name.
        let error = refused(4, "invalid_input") {
            try self.run(world, .assign, person: "Cleo Synthetic", create: true, notify: notified, beforeWrite: {
                added = try? world.fixture.person(in: world.meetingID, identifier: "contact:cleo", name: "Cléo synthetic")
                held = try? self.people(world)
            })
        }

        let body = try #require(error?.errorBody)
        #expect(body.message == "A person with that name was added while the command ran, so nothing was written.")
        #expect(body.fix == "Run the command again: with --create it then names the label after that person.")
        let cleo = try #require(added)
        let now = try people(world)
        #expect(held != nil && now == held, "no second person or participant")
        #expect(try applied(world) == nil)
        #expect(notified.count == 0)

        let again = try run(world, .assign, person: "Cleo Synthetic", create: true)
        #expect(again.createdPerson == nil)
        #expect(try applied(world)?.personID == cleo)
    }

    @Test("--create refuses an id that names nobody as not found, as without --create, and never makes it a name")
    func createRefusesAnUnknownID() throws {
        let world = try world()
        let made = try run(world, .assign, person: "Cleo Synthetic", create: true)
        let cleo = try #require(made.createdPerson?.personID)
        try runUndo(world, try #require(made.undo))
        #expect(try world.fixture.store.personDisplayNames()[cleo] == nil, "the undo removed the person")
        let before = try people(world)

        for value in [cleo, "person:SYNTHETIC-GONE", "manual:gone", "contact:gone", "calendar:gone", "email:gone"] {
            for dryRun in [true, false] {
                let error = refused(3, "not_found") { try self.run(world, .assign, person: value, dryRun: dryRun, create: true) }
                #expect(error?.errorBody.message == "No person is called \"\(value)\".", "\(value)")
                #expect(error?.errorBody.fix?.contains("--create takes a name, never a person id") == true, "\(value)")
            }
            // Without --create the fix does not offer to make the id into a person either.
            let plain = refused(3, "not_found") { try self.run(world, .assign, person: value) }
            #expect(plain?.errorBody.fix?.contains("pass --create") == false, "\(value)")
        }
        // An id-shaped address is not found too, and is never echoed.
        let address = refused(3, "not_found") { try self.run(world, .assign, person: "email:cleo@example.invalid", create: true) }
        #expect(address?.errorBody.message.contains("@") == false && address?.errorBody.fix?.contains("@") == false)

        #expect(try people(world) == before)
        #expect(try applied(world) == nil)
    }

    @Test("a failed speakers call names the store the command opened: the last --db-path and --support-dir, in either form")
    func failureContextTakesTheLastStoreOption() throws {
        let spaced = try #require(SpeakersCommand.failureContext(arguments: [
            "speakers", "show", "404", "--db-path", "/synthetic/a.db", "--support-dir", "/synthetic/sa",
            "--db-path", "/synthetic/b.db", "--support-dir", "/synthetic/sb",
        ]))
        #expect(spaced.command == "muesli-cli speakers show")
        #expect(spaced.context.databaseURL.path == "/synthetic/b.db")
        #expect(spaced.context.supportDirectory.path == "/synthetic/sb")
        let equals = try #require(SpeakersCommand.failureContext(arguments: ["speakers", "show", "404", "--db-path", "/synthetic/a.db", "--db-path=/synthetic/c.db"]))
        #expect(equals.context.databaseURL.path == "/synthetic/c.db")
        let reversed = try #require(SpeakersCommand.failureContext(arguments: ["speakers", "show", "404", "--db-path=/synthetic/c.db", "--db-path", "/synthetic/a.db"]))
        #expect(reversed.context.databaseURL.path == "/synthetic/a.db")
    }

    @Test("--remove-person takes every row naming the person in the meeting's people, so no row is left naming a deleted person")
    func removePersonTakesEveryParticipantRow() throws {
        let world = try world()
        let before = try people(world)
        let made = try run(world, .assign, person: "Cleo Synthetic", create: true)
        let cleo = try #require(made.createdPerson?.personID)
        // A second typed-name row of the same person in this meeting, as adding the name twice leaves.
        execute(world, "INSERT INTO meeting_participants (meeting_id, participant_identifier, display_name, insertion_order, source, person_id) VALUES (\(world.meetingID), 'manual:second', 'Cleo Synthetic', 9, 'manual', '\(cleo)')")
        execute(world, "INSERT INTO meeting_person_identifiers (identifier, person_id) VALUES ('manual:second', '\(cleo)')")

        let undone = try runUndo(world, try #require(made.undo))

        #expect(undone.removedPerson == SpeakerPersonChange(personID: cleo, name: "Cleo Synthetic"))
        #expect(column(world, "SELECT participant_identifier FROM meeting_participants WHERE person_id = '\(cleo)'").isEmpty)
        #expect(try people(world) == before)
    }

    @Test("a rejection on one route leaves the same rejection on another route still to make, in a dry run and a real one alike")
    func rejectionIsPerRoute() throws {
        for dryRun in [true, false] {
            let world = try world()
            try run(world, .reject, person: world.ada, route: .microphone)
            let notified = Counter()

            let payload = try run(world, .reject, person: world.ada, route: .system, dryRun: dryRun, notify: notified)

            #expect(payload.changed, "dry run \(dryRun)")
            #expect(payload.route == SpeakerAudioRoute.system.rawValue)
            #expect(payload.undo == nil && payload.undoNote == SpeakerUndoNote.rejectionStays, "dry run \(dryRun)")
            #expect(notified.count == (dryRun ? 0 : 1), "dry run \(dryRun)")
            let expected = dryRun ? ["microphone|\(world.ada)"] : ["microphone|\(world.ada)", "system|\(world.ada)"]
            #expect(try snapshot(world).rejections == expected, "dry run \(dryRun)")
            guard !dryRun else { continue }

            // The same rejection on the route it is recorded on is a no-op.
            let repeated = Counter()
            let again = try run(world, .reject, person: world.ada, route: .system, notify: repeated)
            #expect(!again.changed && again.undo == nil && again.undoNote == nil)
            #expect(repeated.count == 0)
        }
    }

    @Test("reject without --route takes the route of the person's own row on the label, and a person with a row is always a change")
    func rejectTakesTheRouteOfThePersonsRow() throws {
        for dryRun in [true, false] {
            let world = try world()
            try world.fixture.voiceprint(meetingID: world.meetingID, label: "Speaker 2", route: .microphone, embedding: world.fixture.basis(2))
            try run(world, .assign, label: "Speaker 2", person: world.ben, route: .system)
            // Ada is suggested on the microphone route and was already rejected on the system route the label has.
            try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 2", personID: world.ada, score: 0.7, route: .microphone)
            rejectRaw(world, world.ada, label: "Speaker 2", route: .system)
            let stored = try snapshot(world, label: "Speaker 2")
            let notified = Counter()

            let payload = try run(world, .reject, label: "Speaker 2", person: world.ada, dryRun: dryRun, notify: notified)

            #expect(payload.changed, "dry run \(dryRun)")
            #expect(payload.route == SpeakerAudioRoute.microphone.rawValue, "dry run \(dryRun)")
            #expect(payload.undo == nil && payload.undoNote == SpeakerUndoNote.rejectionStays, "dry run \(dryRun)")
            #expect(payload.after == payload.before && payload.after.personID == world.ben, "dry run \(dryRun)")
            #expect(notified.count == (dryRun ? 0 : 1), "dry run \(dryRun)")
            guard !dryRun else {
                #expect(try snapshot(world, label: "Speaker 2") == stored)
                continue
            }
            let label = try snapshot(world, label: "Speaker 2")
            #expect(label.rows.map(\.personID) == [world.ben], "Ada's suggestion is gone and Ben's name stays")
            #expect(label.rejections == ["microphone|\(world.ada)", "system|\(world.ada)"])

            // With no row left, the label's own route is the default again, and a rejection there is a no-op.
            let again = try run(world, .reject, label: "Speaker 2", person: world.ada)
            #expect(!again.changed && again.route == SpeakerAudioRoute.system.rawValue)
        }
        // A route the operator names wins, and the row it removes on another route makes it a change, while Ben is shown.
        let world = try world()
        try run(world, .assign, label: "Speaker 2", person: world.ben, route: .system)
        try world.fixture.suggest(meetingID: world.meetingID, label: "Speaker 2", personID: world.ada, score: 0.7, route: .microphone)
        rejectRaw(world, world.ada, label: "Speaker 2", route: .system)
        let named = try run(world, .reject, label: "Speaker 2", person: world.ada, route: .system)
        #expect(named.changed && named.route == SpeakerAudioRoute.system.rawValue)
        #expect(try snapshot(world, label: "Speaker 2").rows.map(\.personID) == [world.ben])
        #expect(try snapshot(world, label: "Speaker 2").rejections == ["system|\(world.ada)"])
    }

    @Test("--remove-person keeps the note of a label change no command takes back, ahead of the removed-person note, in a dry run and a real one")
    func removePersonKeepsTheLabelsNote() throws {
        for dryRun in [true, false] {
            let world = try world()
            try world.fixture.voiceprint(meetingID: world.meetingID, label: "Speaker 1", route: .microphone, embedding: world.fixture.basis(2))
            // Ben confirmed on the microphone route leaves his confirmed print there once Cleo names the label on the system route.
            try world.fixture.store.confirmSpeaker(meetingID: world.meetingID, route: .microphone, label: "Speaker 1", personID: world.ben)
            let cleo = try #require(try run(world, .rename, person: "Cleo Synthetic", route: .system, create: true).createdPerson?.personID)
            let micPrint = try world.fixture.store.speakerVoiceprints(meetingID: world.meetingID)
                .first { $0.speakerLabel == "Speaker 1" && $0.route == .microphone }
            #expect(micPrint?.personID == world.ben && micPrint?.confirmed == true)

            let payload = try run(world, .clear, dryRun: dryRun, removePerson: cleo)

            #expect(payload.removedPerson == SpeakerPersonChange(personID: cleo, name: "Cleo Synthetic"), "dry run \(dryRun)")
            #expect(payload.undo == nil, "dry run \(dryRun)")
            #expect(payload.undoNote == SpeakerUndoNote.voiceSamples + " " + SpeakerUndoNote.personRemoved, "dry run \(dryRun)")
            #expect(try world.fixture.store.personDisplayNames()[cleo] == (dryRun ? "Cleo Synthetic" : nil), "dry run \(dryRun)")
        }
    }

    @Test("a failed speakers call whose --db-path or --support-dir is followed by another option names the store as if the option were missing")
    func failureContextSkipsAnOptionAsAValue() throws {
        // The parser refuses an option where the value should be, so the call fails and names no store of its own.
        #expect(throws: (any Error).self) { try SpeakersPeopleCommand.parse(["--db-path", "--limit", "5"]) }
        let fallback = CLIContext(dbPath: nil, supportDir: nil)

        let database = try #require(SpeakersCommand.failureContext(arguments: ["speakers", "people", "--db-path", "--limit", "5"]))
        #expect(database.command == "muesli-cli speakers people")
        #expect(database.context.databaseURL == fallback.databaseURL)
        #expect(!database.context.databaseURL.path.contains("--limit"))
        let support = try #require(SpeakersCommand.failureContext(arguments: ["speakers", "people", "--support-dir", "--query", "ada"]))
        #expect(support.context.supportDirectory == fallback.supportDirectory)
        #expect(support.context.databaseURL == fallback.databaseURL)
        // A store given before with a value stays the one named.
        let earlier = try #require(SpeakersCommand.failureContext(arguments: ["speakers", "show", "404", "--db-path", "/synthetic/a.db", "--db-path", "-x"]))
        #expect(earlier.context.databaseURL.path == "/synthetic/a.db")
    }

    @Test("--create names a label after the one person whose name is an address or a number, as without --create, and never echoes the value")
    func createUsesAPersonNamedByAnIdentifier() throws {
        let world = try world()
        let address = "cleo@example.invalid"
        let phone = "+31 6 1234 5678"
        let cleo = try world.fixture.person(in: world.meetingID, identifier: "contact:cleo", name: address)
        let dave = try world.fixture.person(in: world.meetingID, identifier: "contact:dave", name: phone)
        let before = try people(world)

        let dry = try run(world, .assign, person: address, dryRun: true, create: true)
        #expect(dry.changed && dry.createdPerson == nil && dry.after.personID == cleo && dry.after.name == nil)
        #expect(try applied(world) == nil)
        let assigned = try run(world, .assign, person: address, create: true)
        #expect(assigned.createdPerson == nil && assigned.after.personID == cleo)
        #expect(try applied(world)?.personID == cleo)
        let renamed = try run(world, .rename, person: phone, create: true)
        #expect(renamed.createdPerson == nil && renamed.after.personID == dave)
        #expect(try applied(world)?.personID == dave)
        for payload in [dry, assigned, renamed] {
            let json = String(decoding: try JSONEncoder().encode(payload), as: UTF8.self)
            #expect(!json.contains("@") && !json.contains(phone), "\(json)")
        }
        #expect(try people(world) == before, "no person or participant was made")

        // Two people with the address stay a refusal that lists their ids and not the address.
        _ = try world.fixture.person(in: world.meetingID, identifier: "contact:cleo2", name: address)
        let holders = try world.fixture.store.personDisplayNames().filter { $0.value == address }.map(\.key)
        #expect(holders.count == 2)
        let withTwin = try people(world)
        let ambiguous = refused(4, "invalid_input") { try self.run(world, .rename, person: address, create: true) }
        let body = try #require(ambiguous?.errorBody)
        #expect(holders.allSatisfy { body.message.contains($0) })
        #expect(!body.message.contains("@") && !(body.fix ?? "").contains("@"))
        #expect(try people(world) == withTwin)
        #expect(try applied(world)?.personID == dave)
    }

    @Test("each undo note reads as written, so a note emptied or reworded is caught")
    func undoNotesReadAsWritten() {
        let notes: [(String, String)] = [
            (SpeakerUndoNote.suggestion, "No command restores a suggestion; run `muesli-cli speakers review run` again to propose names."),
            (SpeakerUndoNote.automaticName, "No command restores an automatic name, because naming the person by hand locks the label as your choice and teaches from its voice."),
            (SpeakerUndoNote.reviewBatch, "No command restores the link between this name and the review it came from, so `muesli-cli speakers review undo` would no longer remove it."),
            (SpeakerUndoNote.otherRoute, "No single command restores a label that holds rows on more than one route."),
            (SpeakerUndoNote.routeMove, "No single command restores the name on its own route, because this write moves it to another route."),
            (SpeakerUndoNote.rejectionRemoved, "No command restores the rejection of that person on this label, which this write removes."),
            (SpeakerUndoNote.rejectionUndone, "Naming the person again would also remove an earlier rejection of them on this label, so no command restores it exactly."),
            (SpeakerUndoNote.rejectionStays, "No command removes a rejection once it is recorded."),
            (SpeakerUndoNote.rejectedSuggestion, "No command removes a rejection once it is recorded or restores the suggestion it retracted."),
            (SpeakerUndoNote.unplaced, "No command puts that person back among the names this meeting could not place, which this write clears."),
            (SpeakerUndoNote.unplacedUndone, "Naming the person again would also remove them from the names this meeting could not place, so no command restores it exactly."),
            (SpeakerUndoNote.voiceSamples, "No command restores the voice samples of this label to how they were."),
            (SpeakerUndoNote.createdPersonKept, "The person this write creates is kept, because no command takes the rest of the write back."),
            (SpeakerUndoNote.createdPersonDryRun, "A dry run prints no undo, because the person the write creates has no id yet; the real run prints one that also removes that person."),
            (SpeakerUndoNote.personRemoved, "No command brings back a removed person; `--create` makes a new person with another id."),
        ]
        for (note, text) in notes {
            #expect(note == text)
        }
    }
}
