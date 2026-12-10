// ───────────────────────────────────────────────────────────────
// MODULE: Speaker CLI Remove Person Tests
// ───────────────────────────────────────────────────────────────
import ArgumentParser
import Foundation
import MuesliCore
import SQLite3
import Testing
@testable import MuesliCLI

private final class RemovePersonCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func bump() { lock.lock(); value += 1; lock.unlock() }
    var count: Int { lock.lock(); defer { lock.unlock() }; return value }
}

/// A synthetic library with one meeting, a person from a contact in its people and two labels with prints.
private struct RemovePersonLibrary {
    let fixture: SpeakerCLIFixture
    let meetingID: Int64
    let ada: String
    var context: CLIContext {
        CLIContext(dbPath: fixture.url.path, supportDir: fixture.url.deletingLastPathComponent().path)
    }

    init() throws {
        fixture = try SpeakerCLIFixture()
        meetingID = try fixture.meeting()
        ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: fixture.basis(1))
    }

    /// A person made from a typed name and then taken out of the meeting's people in the app, so only the
    /// person and their typed-name identifier are left, as with a name added by mistake.
    func unusedPerson(_ name: String) throws -> String {
        let identifier = "manual:\(UUID().uuidString)"
        try fixture.store.attachMeetingParticipant(
            meetingID: meetingID,
            participant: MeetingParticipantDraft(participantIdentifier: identifier, displayName: name, emailAddress: nil)
        )
        let personID = try #require(column("SELECT person_id FROM meeting_participants WHERE participant_identifier = '\(identifier)'").first)
        try fixture.store.removeMeetingParticipant(meetingID: meetingID, participantIdentifier: identifier)
        return personID
    }

    func column(_ sql: String) -> [String] {
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        #expect(sqlite3_open(fixture.url.path, &handle) == SQLITE_OK)
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        #expect(sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, "\(sql)")
        var values: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            values.append(sqlite3_column_text(statement, 0).map { String(cString: $0) } ?? "-")
        }
        return values.sorted()
    }

    /// Every row that names a person, in every table that holds a person id, so a test sees any write.
    func dump() -> [String] {
        [
            "SELECT 'person|' || id || '|' || display_name FROM meeting_people",
            "SELECT 'identifier|' || identifier || '|' || person_id FROM meeting_person_identifiers",
            "SELECT 'email|' || person_id || '|' || email || '|' || source_identifier FROM meeting_person_emails",
            "SELECT 'participant|' || meeting_id || '|' || participant_identifier || '|' || COALESCE(person_id, '-') || '|' || source || '|' || is_suppressed FROM meeting_participants",
            "SELECT 'assignment|' || meeting_id || '|' || route || '|' || speaker_label || '|' || person_id || '|' || state FROM meeting_speaker_assignments",
            "SELECT 'print|' || id || '|' || COALESCE(person_id, '-') || '|' || confirmed FROM meeting_speaker_voiceprints",
            "SELECT 'rejection|' || meeting_id || '|' || route || '|' || speaker_label || '|' || person_id FROM meeting_speaker_rejections",
            "SELECT 'unplaced|' || meeting_id || '|' || person_id FROM meeting_speaker_dropped_names",
            "SELECT 'merge|' || id || '|' || target_id || '|' || source_id FROM meeting_people_merges",
            "SELECT 'mergeRow|' || merge_id || '|' || original_person_id FROM meeting_people_merge_speaker_rows",
            "SELECT 'mergeUnplaced|' || merge_id || '|' || original_person_id FROM meeting_people_merge_dropped_names",
        ].flatMap(column)
    }
}

extension SpeakerCLIWriteTests {
    private func removePerson(
        _ library: RemovePersonLibrary,
        _ person: String,
        dryRun: Bool = false,
        notify: RemovePersonCounter = RemovePersonCounter(),
        beforeWrite: @escaping () -> Void = {}
    ) throws -> SpeakerRemovePersonPayload {
        try SpeakerCLI.removePerson(
            context: library.context,
            person: person,
            dryRun: dryRun,
            notify: { notify.bump() },
            beforeWrite: beforeWrite
        )
    }

    /// A refusal pinned to its exit status and error code.
    @discardableResult
    private func refusal<R>(_ exitCode: Int32, _ code: String, _ body: () throws -> R) -> ErrorBody? {
        do {
            _ = try body()
            Issue.record("expected a refusal with exit \(exitCode), but the call succeeded")
            return nil
        } catch let error as CLIError {
            #expect(error.exitCode == exitCode, "expected exit \(exitCode), got \(error)")
            #expect(error.errorBody.code == code, "expected \(code), got \(error)")
            return error.errorBody
        } catch {
            Issue.record("expected a CLIError with exit \(exitCode), got \(error)")
            return nil
        }
    }

    @Test("remove-person removes an unused person by id or by exact name, with their typed-name identifier, and tells the app once")
    func removeCommandRemovesAnUnusedPerson() throws {
        let library = try RemovePersonLibrary()
        let george = try library.unusedPerson("George Synthetic")
        let hal = try library.unusedPerson("Hal Synthetic")
        let others = library.dump().filter { !$0.contains(george) && !$0.contains(hal) }
        #expect(library.column("SELECT count(*) FROM meeting_person_identifiers WHERE person_id = '\(george)'") == ["1"])

        let notified = RemovePersonCounter()
        let byID = try removePerson(library, george, notify: notified)

        #expect(notified.count == 1)
        #expect(byID.action == "remove-person" && byID.changed && !byID.dryRun)
        #expect(byID.removedPerson == SpeakerPersonChange(personID: george, name: "George Synthetic"))
        #expect(!byID.nameIsIdentifier)
        #expect(byID.identifiersRemoved == [SpeakerIdentifierCount(kind: "typedName", count: 1)])
        #expect(byID.undo == nil && byID.undoNote == SpeakerUndoNote.personRemovedBackup)
        #expect(try library.fixture.store.personDisplayNames()[george] == nil)
        #expect(library.dump().filter { $0.contains(george) }.isEmpty, "no row names George any more")

        // An exact name, compared without case as the other writes compare it, finds the one person.
        let byName = try removePerson(library, "hal synthetic", notify: notified)
        #expect(notified.count == 2)
        #expect(byName.removedPerson == SpeakerPersonChange(personID: hal, name: "Hal Synthetic"))
        #expect(library.dump() == others, "only the two people and their identifiers went")

        // Removed is gone: the id names nobody now.
        refusal(3, "not_found") { try self.removePerson(library, george, notify: notified) }
        #expect(notified.count == 2)
    }

    @Test("a dry run of remove-person writes nothing, byte for byte, tells nobody and predicts the real run")
    func removeCommandDryRun() throws {
        let library = try RemovePersonLibrary()
        let george = try library.unusedPerson("George Synthetic")
        let path = library.fixture.url.path
        var handle: OpaquePointer?
        #expect(sqlite3_open(path, &handle) == SQLITE_OK)
        #expect(sqlite3_exec(handle, "PRAGMA journal_mode=DELETE", nil, nil, nil) == SQLITE_OK)
        sqlite3_close(handle)
        // No connection is open now, so a shared-memory file the switch left behind is stale and safe to drop.
        try? FileManager.default.removeItem(atPath: path + "-shm")
        let bytes = try Data(contentsOf: library.fixture.url)

        try SpeakersRemovePersonCommand.parse([george, "--dry-run", "--db-path", path, "--support-dir", library.fixture.url.deletingLastPathComponent().path]).run()

        #expect(try Data(contentsOf: library.fixture.url) == bytes, "remove-person --dry-run wrote to the file")
        #expect(!FileManager.default.fileExists(atPath: path + "-wal"))
        #expect(!FileManager.default.fileExists(atPath: path + "-shm"))
        let stored = library.dump()

        let notified = RemovePersonCounter()
        let dry = try removePerson(library, george, dryRun: true, notify: notified)
        #expect(notified.count == 0)
        #expect(library.dump() == stored)
        #expect(dry.dryRun && dry.changed)

        let real = try removePerson(library, george, notify: notified)
        #expect(notified.count == 1)
        #expect(!real.dryRun)
        #expect(dry.removedPerson == real.removedPerson && dry.nameIsIdentifier == real.nameIsIdentifier)
        #expect(dry.identifiersRemoved == real.identifiersRemoved && dry.identifiersRemoved == [SpeakerIdentifierCount(kind: "typedName", count: 1)])
        #expect(dry.undo == nil && real.undo == nil && dry.undoNote == real.undoNote)
        #expect(library.dump() != stored, "the real run removed what the dry run named")
        #expect(try library.fixture.store.personDisplayNames()[george] == nil)
    }

    /// One row of one use, as only that row can hold a person, so each line of the store's check is pinned on its own.
    private enum RemovePersonUse: CaseIterable {
        case meetingPeople, calendarAttendee, address, contactIdentifier, calendarIdentifier, emailIdentifier, otherIdentifier
        case appliedName, suggestion, voicePrint, rejection, unplacedName, merge, mergeTarget, mergeSpeakerRow, mergeUnplacedName

        var kind: DictationStore.PersonUseKind {
            switch self {
            case .meetingPeople: return .meetingPeople
            case .calendarAttendee: return .calendarAttendee
            case .address: return .address
            case .contactIdentifier: return .contactIdentifier
            case .calendarIdentifier: return .calendarIdentifier
            case .emailIdentifier: return .emailIdentifier
            case .otherIdentifier: return .otherIdentifier
            case .appliedName: return .appliedName
            case .suggestion: return .suggestion
            case .voicePrint: return .voicePrint
            case .rejection: return .rejection
            case .unplacedName: return .unplacedName
            case .merge, .mergeTarget, .mergeSpeakerRow, .mergeUnplacedName: return .peopleMerge
            }
        }

        /// Whether the rows of this use belong to a meeting, which the refusal then names.
        var hasMeeting: Bool {
            ![.address, .contactIdentifier, .calendarIdentifier, .emailIdentifier, .otherIdentifier, .merge, .mergeTarget, .mergeSpeakerRow].contains(self)
        }

        func sql(_ person: String, meetingID: Int64) -> String {
            switch self {
            case .meetingPeople:
                return "INSERT INTO meeting_participants (meeting_id, participant_identifier, display_name, insertion_order, source, person_id) VALUES (\(meetingID), 'manual:george-again', 'George Synthetic', 9, 'manual', '\(person)')"
            case .calendarAttendee:
                // The hidden row the app keeps for an attendee removed from the meeting's people.
                return "INSERT INTO meeting_participants (meeting_id, participant_identifier, display_name, email_address, insertion_order, source, is_suppressed, person_id) VALUES (\(meetingID), 'email:george@example.invalid', 'George Synthetic', 'george@example.invalid', 9, 'calendar', 1, '\(person)')"
            case .address:
                return "INSERT INTO meeting_person_emails (person_id, email, source_identifier) VALUES ('\(person)', 'george@example.invalid', 'manual:mail')"
            case .contactIdentifier:
                return "INSERT INTO meeting_person_identifiers (identifier, person_id) VALUES ('contact:SYNTHETIC-GEORGE', '\(person)')"
            case .calendarIdentifier:
                return "INSERT INTO meeting_person_identifiers (identifier, person_id) VALUES ('calendar:synthetic-george', '\(person)')"
            case .emailIdentifier:
                return "INSERT INTO meeting_person_identifiers (identifier, person_id) VALUES ('email:george@example.invalid', '\(person)')"
            case .otherIdentifier:
                return "INSERT INTO meeting_person_identifiers (identifier, person_id) VALUES ('import:synthetic-george', '\(person)')"
            case .appliedName:
                return "INSERT INTO meeting_speaker_assignments (meeting_id, route, speaker_label, person_id, score, source, state, locked, created_at, updated_at) VALUES (\(meetingID), 'system', 'Speaker 1', '\(person)', NULL, 'user', 'applied', 1, 1, 1)"
            case .suggestion:
                return "INSERT INTO meeting_speaker_assignments (meeting_id, route, speaker_label, person_id, score, source, state, locked, created_at, updated_at) VALUES (\(meetingID), 'system', 'Speaker 2', '\(person)', 0.7, 'voice', 'suggested', 0, 1, 1)"
            case .voicePrint:
                return "UPDATE meeting_speaker_voiceprints SET person_id = '\(person)', confirmed = 0 WHERE meeting_id = \(meetingID) AND speaker_label = 'Speaker 2'"
            case .rejection:
                return "INSERT INTO meeting_speaker_rejections (meeting_id, route, speaker_label, person_id, created_at) VALUES (\(meetingID), 'system', 'Speaker 1', '\(person)', 1)"
            case .unplacedName:
                return "INSERT INTO meeting_speaker_dropped_names (meeting_id, person_id, created_at) VALUES (\(meetingID), '\(person)', 1)"
            case .merge:
                return "INSERT INTO meeting_people_merges (id, target_id, source_id, target_name, source_name, created_at, undone) VALUES ('merge-synthetic', 'person:synthetic-target', '\(person)', 'Target Synthetic', 'George Synthetic', 1, 1)"
            case .mergeTarget:
                // The person a merge folded another one into, so the merge record names them as its target.
                return "INSERT INTO meeting_people_merges (id, target_id, source_id, target_name, source_name, created_at, undone) VALUES ('merge-synthetic', '\(person)', 'person:synthetic-source', 'George Synthetic', 'Source Synthetic', 1, 1)"
            case .mergeSpeakerRow:
                return "INSERT INTO meeting_people_merge_speaker_rows (merge_id, kind, row_key, original_person_id) VALUES ('merge-synthetic', 'assignment', 'synthetic-row', '\(person)')"
            case .mergeUnplacedName:
                return "INSERT INTO meeting_people_merge_dropped_names (merge_id, meeting_id, original_person_id, target_had_entry, created_at) VALUES ('merge-synthetic', \(meetingID), '\(person)', 0, 1)"
            }
        }
    }

    /// Text of the rows the uses above write that must never reach an envelope: addresses and identifier values.
    private static let privateValues = ["@", "example.invalid", "SYNTHETIC-GEORGE", "synthetic-george", "import:", "manual:mail", "george-again"]

    @Test("remove-person refuses a person any one use still refers to, writes nothing, and names the kind, the count and the meeting but nothing private")
    func removeCommandRefusesEachUse() throws {
        for use in RemovePersonUse.allCases {
            let library = try RemovePersonLibrary()
            let george = try library.unusedPerson("George Synthetic")
            library.fixture.execute(use.sql(george, meetingID: library.meetingID))
            let stored = library.dump()

            let check = try library.fixture.store.personRemovalCheck(personID: george)
            #expect(!check.canRemove && check.uses.map(\.kind) == [use.kind], "\(use): \(check.uses)")
            #expect(check.uses.first?.count == 1, "\(use)")
            #expect(check.uses.first?.meetingIDs == (use.hasMeeting ? [library.meetingID] : []), "\(use)")

            for dryRun in [true, false] {
                let notified = RemovePersonCounter()
                let body = refusal(4, "invalid_input") { try self.removePerson(library, george, dryRun: dryRun, notify: notified) }
                let message = body?.message ?? ""
                let fix = body?.fix ?? ""
                let meetings = use.hasMeeting ? " (meeting \(library.meetingID))" : ""
                #expect(message.contains("\(use.kind.rawValue) 1\(meetings)"), "\(use): \(message)")
                #expect(message.contains(george), "\(use): the refusal names the person by id")
                #expect(!message.contains("George Synthetic"), "\(use): never the stored name, which can be an address")
                for value in Self.privateValues {
                    #expect(!message.contains(value) && !fix.contains(value), "\(use) leaked \(value): \(message) \(fix)")
                }
                #expect(notified.count == 0, "\(use)")
                #expect(library.dump() == stored, "\(use): nothing was written")
            }
        }
    }

    @Test("a person in another meeting's people is refused with every meeting id and the fix to remove them there first")
    func removeCommandRefusesAPersonInMeetingPeople() throws {
        let library = try RemovePersonLibrary()
        let george = try library.unusedPerson("George Synthetic")
        let other = try library.fixture.meeting(title: "Other synthetic meeting", startOffset: 600)
        // The app's add-by-name in two meetings: the command is scoped to no meeting, so neither row is exempt.
        for meetingID in [library.meetingID, other] {
            library.fixture.execute("INSERT INTO meeting_participants (meeting_id, participant_identifier, display_name, insertion_order, source, person_id) VALUES (\(meetingID), 'manual:george-\(meetingID)', 'George Synthetic', 9, 'manual', '\(george)')")
        }
        let stored = library.dump()

        let check = try library.fixture.store.personRemovalCheck(personID: george)
        #expect(check.uses == [DictationStore.PersonUse(kind: .meetingPeople, count: 2, meetingIDs: [library.meetingID, other])])
        let body = try #require(refusal(4, "invalid_input") { try self.removePerson(library, george) })

        #expect(body.message.contains("meetingPeople 2 (meetings \(library.meetingID), \(other))"), "\(body.message)")
        #expect(body.fix == SpeakerCLI.meetingPeopleFix([library.meetingID, other]), "\(body.fix ?? "")")
        #expect(library.dump() == stored)
    }

    @Test("a calendar attendee, a contact and an address are refused with the reason removing them would not hold or would lose data")
    func removeCommandRefusesCalendarContactAndAddressWithAReason() throws {
        let cases: [(RemovePersonUse, String)] = [
            (.calendarAttendee, SpeakerCLI.calendarRefusalReason),
            (.calendarIdentifier, SpeakerCLI.calendarRefusalReason),
            (.emailIdentifier, SpeakerCLI.calendarRefusalReason),
            (.contactIdentifier, SpeakerCLI.contactRefusalReason),
            (.address, SpeakerCLI.addressRefusalReason),
        ]
        for (use, reason) in cases {
            let library = try RemovePersonLibrary()
            let george = try library.unusedPerson("George Synthetic")
            library.fixture.execute(use.sql(george, meetingID: library.meetingID))
            let body = refusal(4, "invalid_input") { try self.removePerson(library, george) }
            #expect(body?.fix?.contains(reason) == true, "\(use): \(body?.fix ?? "")")
        }
        // A person from a contact who is also in a meeting's people gets both reasons.
        let library = try RemovePersonLibrary()
        let body = try #require(refusal(4, "invalid_input") { try self.removePerson(library, "Ada Synthetic") })
        #expect(body.message.contains("meetingPeople 1 (meeting \(library.meetingID))") && body.message.contains("contactIdentifier 1"), "\(body.message)")
        #expect(body.fix?.contains(SpeakerCLI.contactRefusalReason) == true && body.fix?.contains(SpeakerCLI.meetingPeopleFix([library.meetingID])) == true)
        #expect(try library.fixture.store.personDisplayNames()[library.ada] == "Ada Synthetic")
    }

    @Test("remove-person refuses a name several people share with their ids, and never echoes an address or a number")
    func removeCommandResolvesLikeTheOtherWrites() throws {
        let library = try RemovePersonLibrary()
        let first = try library.unusedPerson("George Synthetic")
        let second = try library.unusedPerson("George Synthetic")
        let stored = library.dump()

        let ambiguous = try #require(refusal(4, "invalid_input") { try self.removePerson(library, "George Synthetic") })
        #expect(ambiguous.message.contains(first) && ambiguous.message.contains(second))
        #expect(library.dump() == stored)

        for value in ["nobody@example.invalid", "+31 6 1234 5678"] {
            let unknown = try #require(refusal(3, "not_found") { try self.removePerson(library, value) })
            #expect(!unknown.message.contains(value) && !(unknown.fix ?? "").contains(value) && !unknown.message.contains("@"))
        }
        refusal(3, "not_found") { try self.removePerson(library, "person:SYNTHETIC-GONE") }
        let blank = try #require(refusal(4, "invalid_input") { try self.removePerson(library, "  ") })
        #expect(!blank.message.contains("--person"), "the person is an argument here, not an option: \(blank.message)")
        #expect(library.dump() == stored)

        // A person whose name is an address: found by it, removed, and the payload prints no name.
        let address = "george@example.invalid"
        let named = try library.unusedPerson(address)
        let dry = try removePerson(library, address, dryRun: true)
        #expect(dry.removedPerson == SpeakerPersonChange(personID: named, name: nil) && dry.nameIsIdentifier)
        let json = String(decoding: try JSONEncoder().encode(dry), as: UTF8.self)
        #expect(!json.contains("@") && json.contains("\"name\":null"), "\(json)")

        // In use, the refusal names the id and neither the address it was found by nor the stored name.
        library.fixture.execute("INSERT INTO meeting_speaker_dropped_names (meeting_id, person_id, created_at) VALUES (\(library.meetingID), '\(named)', 1)")
        let inUse = try #require(refusal(4, "invalid_input") { try self.removePerson(library, address) })
        #expect(inUse.message.contains(named))
        #expect(!inUse.message.contains("@") && !(inUse.fix ?? "").contains("@"), "\(inUse.message) \(inUse.fix ?? "")")
        #expect(try library.fixture.store.personDisplayNames()[named] == address)
    }

    @Test("a use another process adds between the read and the write makes remove-person refuse and write nothing")
    func removeCommandRechecksInsideTheWrite() throws {
        let uses: [RemovePersonUse] = [.meetingPeople, .suggestion, .calendarAttendee]
        for use in uses {
            let library = try RemovePersonLibrary()
            let george = try library.unusedPerson("George Synthetic")
            let notified = RemovePersonCounter()
            var stored: [String] = []

            let body = refusal(4, "invalid_input") {
                try self.removePerson(library, george, notify: notified, beforeWrite: {
                    library.fixture.execute(use.sql(george, meetingID: library.meetingID))
                    stored = library.dump()
                })
            }

            #expect(body?.message.contains("while the command ran") == true, "\(use): \(body?.message ?? "")")
            #expect(body?.message.contains("\(use.kind.rawValue) 1") == true, "\(use)")
            #expect(!stored.isEmpty && library.dump() == stored, "\(use): nothing was written")
            #expect(try library.fixture.store.personDisplayNames()[george] == "George Synthetic", "\(use)")
            #expect(notified.count == 0, "\(use)")
        }
    }

    @Test("a person another process removes between the read and the write is not found, and remove-person tells nobody")
    func removeCommandFindsThePersonGoneInsideTheWrite() throws {
        let library = try RemovePersonLibrary()
        let george = try library.unusedPerson("George Synthetic")
        let notified = RemovePersonCounter()
        var stored: [String] = []

        let body = refusal(3, "not_found") {
            try self.removePerson(library, george, notify: notified, beforeWrite: {
                library.fixture.execute("DELETE FROM meeting_person_identifiers WHERE person_id = '\(george)'; DELETE FROM meeting_people WHERE id = '\(george)'")
                stored = library.dump()
            })
        }

        #expect(body?.message == "Person \(george) was removed while the command ran.", "\(body?.message ?? "")")
        #expect(notified.count == 0)
        #expect(!stored.isEmpty && library.dump() == stored, "nothing was written")
        // The store reports the person as missing rather than as removed by this call.
        let result = try library.fixture.store.removeUnusedPerson(personID: george)
        #expect(!result.exists && !result.canRemove)
    }

    @Test("remove-person parses its person and --dry-run, is registered under speakers and is listed in the spec")
    func removeCommandParsesAndIsListed() throws {
        let parsed = try SpeakersRemovePersonCommand.parse(["person:synthetic", "--dry-run", "--db-path", "/synthetic/a.db"])
        #expect(parsed.person == "person:synthetic" && parsed.dryRun && parsed.global.dbPath == "/synthetic/a.db")
        #expect(try SpeakersRemovePersonCommand.parse(["George Synthetic"]).dryRun == false)
        #expect(SpeakersCommand.configuration.subcommands.contains { $0 == SpeakersRemovePersonCommand.self })
        #expect(SpeakersCommand.failureContext(arguments: ["speakers", "remove-person", "x"])?.command == "muesli-cli speakers remove-person")

        let spec = try #require(MuesliCLI.specPayload().commands.first { $0.name == "speakers remove-person" })
        #expect(spec.usage == "muesli-cli speakers remove-person <person> [--dry-run] [--db-path <path>] [--support-dir <dir>]")
        #expect(!spec.examples.isEmpty && spec.examples.allSatisfy { $0.hasPrefix("muesli-cli speakers remove-person ") && !$0.contains("@") })
    }

    @Test("a parse failure of remove-person never repeats the person it was given")
    func removeCommandParseFailureHidesThePerson() {
        let phone = "+31 6 1234 5678"
        let arguments = ["speakers", "remove-person", "George Synthetic", phone]
        let message = SpeakersCommand.withoutPrivateValues("Unexpected argument '\(phone)'", arguments: arguments)
        #expect(!message.contains(phone), "\(message)")
        let named = SpeakersCommand.withoutPrivateValues("Unexpected argument 'George Synthetic'", arguments: arguments)
        #expect(!named.contains("George Synthetic"), "\(named)")
    }

    @Test("the undo note of remove-person reads as written")
    func removeCommandUndoNoteReadsAsWritten() {
        #expect(SpeakerUndoNote.personRemovedBackup == "No command brings back a removed person; `--create` makes a new person with another id. "
            + "Muesli keeps no backup of its own: to keep a way back, copy the database named in meta.dbPath before the real run, "
            + "with Muesli quit or with `sqlite3 <db> '.backup <copy>'`.")
    }
}
