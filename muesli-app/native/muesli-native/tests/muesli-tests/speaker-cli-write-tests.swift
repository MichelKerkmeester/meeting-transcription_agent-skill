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

    private func world(suggest: Bool = false) throws -> World {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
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
        dryRun: Bool = false,
        notify: Counter = Counter(),
        beforeWrite: @escaping () -> Void = {}
    ) throws -> SpeakerWritePayload {
        try SpeakerCLI.write(
            context: world.context,
            action: action,
            meetingID: world.meetingID,
            label: label,
            person: person,
            route: nil,
            dryRun: dryRun,
            notify: { notify.bump() },
            beforeWrite: beforeWrite
        )
    }

    private func applied(_ world: World, label: String = "Speaker 1") throws -> SpeakerAssignment? {
        try world.fixture.store.speakerAssignments(meetingID: world.meetingID).first { $0.speakerLabel == label && $0.state == .applied }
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
        #expect(payload.undo?.contains("speakers clear") == true)
        #expect(notified.count == 1)
    }

    @Test("assign refuses a label that already has a name, and rename refuses one that has none")
    func assignAndRenamePreconditions() throws {
        let world = try world()
        #expect(throws: CLIError.self) { try self.run(world, .rename, person: world.ada) }
        try run(world, .assign, person: world.ada)
        let notified = Counter()
        #expect(throws: CLIError.self) { try self.run(world, .assign, person: world.ben, notify: notified) }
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

    @Test("a dry run writes nothing and predicts exactly what the real run then does", arguments: [SpeakerWriteAction.assign, .clear, .accept, .reject])
    func dryRunPredictsTheRealRun(action: SpeakerWriteAction) throws {
        let dry = try world(suggest: true)
        let real = try world(suggest: true)
        let label = "Speaker 2"
        let person: String? = (action == .clear) ? nil : dry.ben
        let realPerson: String? = (action == .clear) ? nil : real.ben
        if action == .clear {
            try dry.fixture.store.confirmSpeaker(meetingID: dry.meetingID, route: .system, label: label, personID: dry.ada)
            try real.fixture.store.confirmSpeaker(meetingID: real.meetingID, route: .system, label: label, personID: real.ada)
        }
        let before = try dry.fixture.store.speakerAssignments(meetingID: dry.meetingID)
        let printsBefore = try dry.fixture.store.speakerVoiceprints(meetingID: dry.meetingID).map { "\($0.speakerLabel)|\($0.confirmed)|\($0.personID ?? "-")" }
        let notified = Counter()

        let predicted = try run(dry, action, label: label, person: person, dryRun: true, notify: notified)
        let actual = try run(real, action, label: label, person: realPerson)

        #expect(try dry.fixture.store.speakerAssignments(meetingID: dry.meetingID) == before)
        #expect(try dry.fixture.store.speakerRejectionRecords(meetingID: dry.meetingID).isEmpty)
        #expect(try dry.fixture.store.speakerVoiceprints(meetingID: dry.meetingID).map { "\($0.speakerLabel)|\($0.confirmed)|\($0.personID ?? "-")" } == printsBefore)
        #expect((predicted.undo == nil) == (actual.undo == nil))
        #expect(notified.count == 0)
        #expect(predicted.dryRun)
        #expect(predicted.changed == actual.changed)
        #expect(predicted.before.name == actual.before.name)
        #expect(predicted.before.state == actual.before.state)
        #expect(predicted.after.state == actual.after.state)
        #expect(predicted.after.locked == actual.after.locked)
        #expect(predicted.after.name == actual.after.name)
        #expect((predicted.after.personID == nil) == (actual.after.personID == nil))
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

        let notified = Counter()
        let again = try run(world, .accept, label: "Speaker 2", person: world.ben, notify: notified)
        #expect(!again.changed)
        #expect(notified.count == 0)
    }

    @Test("accept names the person it was given only when that person is the suggestion")
    func acceptWrongPerson() throws {
        let world = try world(suggest: true)
        #expect(throws: CLIError.self) { try self.run(world, .accept, label: "Speaker 2", person: world.ada) }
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
        #expect(payload.undo?.contains("speakers assign") == true)
    }

    @Test("a person is found by id or by exact name, and an unknown or ambiguous one is refused with the ids")
    func personResolution() throws {
        let world = try world()
        let twin = try world.fixture.person(in: world.meetingID, identifier: "contact:ada2", name: "Ada Synthetic")

        let ambiguous = #expect(throws: CLIError.self) { try self.run(world, .assign, person: "Ada Synthetic") }
        if case .invalidInput(let message, _)? = ambiguous {
            #expect(message.contains(world.ada) && message.contains(twin))
        }
        #expect(throws: CLIError.self) { try self.run(world, .assign, person: "Nobody Synthetic") }
        _ = try run(world, .assign, person: world.ben)
        #expect(try applied(world)?.personID == world.ben)
    }

    @Test("a channel label and a label the meeting does not have are refused")
    func labelValidation() throws {
        let world = try world()
        #expect(throws: CLIError.self) { try self.run(world, .assign, label: "Others", person: world.ada) }
        #expect(throws: CLIError.self) { try self.run(world, .assign, label: "Speaker 9", person: world.ada) }
        #expect(throws: CLIError.self) { try SpeakerCLI.write(context: world.context, action: .assign, meetingID: 404, label: "Speaker 1", person: world.ada, route: nil, dryRun: false, notify: {}) }
    }

    @Test("running the printed undo of an assign returns the label to how it was")
    func undoRoundTrip() throws {
        let world = try world()
        let payload = try run(world, .assign, person: world.ada)
        #expect(payload.undo?.hasPrefix("muesli-cli speakers clear \(world.meetingID)") == true)

        try run(world, .clear)

        #expect(try applied(world) == nil)
        #expect(try world.fixture.store.speakerDisplayNames(meetingID: world.meetingID).isEmpty)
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
        #expect(throws: CLIError.self) { try SpeakerCLI.parseRoute("loud") }
    }

    @Test("a name another writer set after the read is never replaced, removed or brought back")
    func changedMeanwhileIsRefused() throws {
        let world = try world()
        let service = SpeakerAssignmentService(store: world.fixture.store, settings: { SpeakerIdentitySettings() })
        let writer = { (personID: String) in
            try? service.assign(meetingID: world.meetingID, route: .system, label: "Speaker 1", personID: personID)
        }

        // The command saw an unnamed label, the app then named it Ada.
        #expect(throws: CLIError.self) { try self.run(world, .assign, person: world.ben, beforeWrite: { writer(world.ada) }) }
        #expect(try applied(world)?.personID == world.ada)

        // The command saw Ada, the app then renamed to Ben, so clear must not erase Ben.
        #expect(throws: CLIError.self) { try self.run(world, .clear, beforeWrite: { writer(world.ben) }) }
        #expect(try applied(world)?.personID == world.ben)

        // The command saw Ben, the app then cleared the label, so rename must not bring a name back.
        #expect(throws: CLIError.self) {
            try self.run(world, .rename, person: world.ada, beforeWrite: { try? service.clear(meetingID: world.meetingID, route: .system, label: "Speaker 1") })
        }
        #expect(try applied(world) == nil)
    }

    @Test("rejecting someone who is not on the label prints no undo, rejecting the shown name prints one")
    func rejectUndoOnlyWhenItIsOne() throws {
        let world = try world()
        let stranger = try run(world, .reject, person: world.ada)
        #expect(stranger.changed && stranger.undo == nil)

        try run(world, .assign, person: world.ben)
        let shown = try run(world, .reject, person: world.ben)
        #expect(shown.undo?.contains("speakers assign") == true)
    }

    @Test("the undo of a clear names the route the name was on")
    func clearUndoCarriesTheRoute() throws {
        let world = try world()
        try run(world, .assign, person: world.ada)

        let payload = try run(world, .clear)

        #expect(payload.undo?.hasSuffix("--route system") == true)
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
}
