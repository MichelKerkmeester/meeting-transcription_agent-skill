// ───────────────────────────────────────────────────────────────
// MODULE: Speaker CLI Binary Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing

private final class SpeakerCLIBinaryTestBundle: NSObject {}

/// Runs the built `muesli-cli` the way an agent does, so the envelope, the exit status and the
/// command's own `run()` are what is tested. Every call names a temporary store, and the child
/// never sees the store variables of the environment, so nothing reaches the operator's library.
@Suite("Speaker CLI binary", .serialized)
struct SpeakerCLIBinaryTests {
    private struct Result {
        let code: Int32
        let stdout: String
        let stderr: String
        var json: [String: Any]? {
            (try? JSONSerialization.jsonObject(with: Data(stdout.utf8))) as? [String: Any]
        }
    }

    private func runCLI(_ arguments: [String], dbPath: String, supportDir: URL) throws -> Result {
        let directory = Bundle(for: SpeakerCLIBinaryTestBundle.self).bundleURL.deletingLastPathComponent()
        let binary = directory.appendingPathComponent("muesli-cli")
        try #require(FileManager.default.isExecutableFile(atPath: binary.path))
        let process = Process(), output = Pipe(), errors = Pipe()
        process.executableURL = binary
        process.arguments = ["speakers"] + arguments + ["--db-path", dbPath, "--support-dir", supportDir.path]
        var env = ProcessInfo.processInfo.environment
        env.removeValue(forKey: "MUESLI_DB_PATH"); env.removeValue(forKey: "MUESLI_SUPPORT_DIR")
        process.environment = env
        process.standardOutput = output; process.standardError = errors
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        let stderr = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Result(code: process.terminationStatus, stdout: String(decoding: data, as: UTF8.self), stderr: String(decoding: stderr, as: UTF8.self))
    }

    /// An empty support directory of its own, so no settings file of another test is read.
    private func withSupport<T>(_ body: (URL) throws -> T) throws -> T {
        let support = FileManager.default.temporaryDirectory.appendingPathComponent("muesli-speaker-binary-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: support) }
        return try body(support)
    }

    /// One failure envelope on stdout, with the exit status, error code and command it names.
    @discardableResult
    private func failure(_ result: Result, exit: Int32, code: String, command: String, dbPath: String) throws -> [String: Any] {
        #expect(result.code == exit, "exit \(result.code), stdout \(result.stdout), stderr \(result.stderr)")
        let json = try #require(result.json, "stdout holds one JSON envelope: \(result.stdout) \(result.stderr)")
        #expect(json["ok"] as? Bool == false)
        #expect(json["command"] as? String == command)
        let error = try #require(json["error"] as? [String: Any])
        #expect(error["code"] as? String == code)
        #expect(error["message"] is String)
        let meta = try #require(json["meta"] as? [String: Any])
        #expect(meta["dbPath"] as? String == dbPath)
        #expect(meta["schemaVersion"] as? Int == 1)
        return error
    }

    @Test("a missing database is reported as database_unavailable with exit 5 in a failure envelope")
    func missingDatabase() throws {
        try withSupport { support in
            let absent = support.appendingPathComponent("absent.db").path
            for (arguments, command) in [(["show", "1"], "muesli-cli speakers show"), (["people"], "muesli-cli speakers people"),
                                         (["review", "list"], "muesli-cli speakers review list")] {
                let result = try runCLI(arguments, dbPath: absent, supportDir: support)
                try failure(result, exit: 5, code: "database_unavailable", command: command, dbPath: absent)
            }
            #expect(!FileManager.default.fileExists(atPath: absent))
        }
    }

    @Test("a meeting that does not exist is not_found with exit 3, and a missing --label is invalid_input with exit 4")
    func notFoundAndInvalidInput() throws {
        let fixture = try SpeakerCLIFixture()
        try withSupport { support in
            let path = fixture.url.path
            try failure(try runCLI(["show", "404"], dbPath: path, supportDir: support), exit: 3, code: "not_found", command: "muesli-cli speakers show", dbPath: path)
            let missingLabel = try runCLI(["assign", "1", "--person", "p1", "--dry-run"], dbPath: path, supportDir: support)
            let error = try failure(missingLabel, exit: 4, code: "invalid_input", command: "muesli-cli speakers assign", dbPath: path)
            #expect(error["fix"] as? String == "Run `muesli-cli spec` for valid usage.")
            let missingBatch = try runCLI(["review", "accept"], dbPath: path, supportDir: support)
            try failure(missingBatch, exit: 4, code: "invalid_input", command: "muesli-cli speakers review accept", dbPath: path)
        }
    }

    @Test("a failing call that was given an address never prints it, on stdout or on stderr")
    func addressIsNeverEchoed() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        try fixture.voiceprint(meetingID: meetingID, embedding: fixture.basis(0))
        let address = "synthetic@example.invalid"
        try withSupport { support in
            let path = fixture.url.path
            let cases: [([String], Int32, String, String)] = [
                (["assign", "\(meetingID)", "--label", "Speaker 1", "--person", address, "--dry-run"], 3, "not_found", "muesli-cli speakers assign"),
                (["clear", "\(meetingID)", "--label", "Speaker 1", "--person", address, "--dry-run"], 4, "invalid_input", "muesli-cli speakers clear"),
                (["assign", address, "--label", "Speaker 1", "--person", address, "--dry-run"], 4, "invalid_input", "muesli-cli speakers assign"),
                (["show", address], 4, "invalid_input", "muesli-cli speakers show"),
                (["people", "--query", address, "--limit", address], 4, "invalid_input", "muesli-cli speakers people"),
            ]
            for (arguments, exit, code, command) in cases {
                let result = try runCLI(arguments, dbPath: path, supportDir: support)
                try failure(result, exit: exit, code: code, command: command, dbPath: path)
                #expect(!result.stdout.contains("@") && !result.stderr.contains("@"), "\(arguments): \(result.stdout) \(result.stderr)")
            }
            #expect(try fixture.store.speakerAssignments(meetingID: meetingID).isEmpty)
        }
    }

    /// The words of a printed undo after `muesli-cli speakers`. The undo names this store; the runner adds the
    /// same store, so those words are left out.
    private func undoArguments(_ undo: String, path: String, support: URL) throws -> [String] {
        let words = SpeakerCLIFixture.shellWords(undo)
        #expect(Array(words.prefix(2)) == ["muesli-cli", "speakers"])
        var arguments: [String] = []
        var index = 2
        while index < words.count {
            if words[index] == "--db-path" || words[index] == "--support-dir" {
                #expect(index + 1 < words.count && [path, support.path].contains(words[index + 1]))
                index += 2
            } else {
                arguments.append(words[index])
                index += 1
            }
        }
        return arguments
    }

    @Test("a failed call given --db-path twice names the store the command opened, the last one, in meta.dbPath")
    func repeatedStoreOptionNamesTheLast() throws {
        let fixture = try SpeakerCLIFixture()
        try withSupport { support in
            let path = fixture.url.path
            let other = support.appendingPathComponent("other-absent.db").path
            // The runner appends --db-path with the fixture's store, so the store given here comes first.
            let result = try runCLI(["show", "404", "--db-path", other], dbPath: path, supportDir: support)
            try failure(result, exit: 3, code: "not_found", command: "muesli-cli speakers show", dbPath: path)
            #expect(!FileManager.default.fileExists(atPath: other))
        }
    }

    @Test("--remove-person reports in meta.warnings: the dry run says what the real run checks, and a real run that keeps a person in use says why")
    func removePersonWarningsReachTheEnvelope() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: fixture.basis(1))
        try withSupport { support in
            let path = fixture.url.path
            let assign = { (label: String) in ["assign", "\(meetingID)", "--label", label, "--person", "Jane Synthetic", "--create"] }
            let made = try runCLI(assign("Speaker 1"), dbPath: path, supportDir: support)
            #expect(made.code == 0, "\(made.stdout) \(made.stderr)")
            let data = try #require(made.json?["data"] as? [String: Any])
            let jane = try #require((data["createdPerson"] as? [String: Any])?["personID"] as? String)
            let undo = try undoArguments(try #require(data["undo"] as? String), path: path, support: support)

            let dry = try runCLI(undo + ["--dry-run"], dbPath: path, supportDir: support)
            #expect(dry.code == 0, "\(dry.stdout) \(dry.stderr)")
            #expect((dry.json?["meta"] as? [String: Any])?["warnings"] as? [String] == [
                "A dry run does not check whether anything else uses the person; the real run removes them only when nothing else does, "
                    + "and otherwise keeps them, still changes the label and prints the undo of that label change.",
            ])
            #expect(((dry.json?["data"] as? [String: Any])?["removedPerson"] as? [String: Any])?["personID"] as? String == jane)

            // Another label reuses Jane by name, so the undo of the first assign keeps her.
            let reused = try runCLI(assign("Speaker 2"), dbPath: path, supportDir: support)
            #expect(reused.code == 0, "\(reused.stdout) \(reused.stderr)")
            #expect((reused.json?["data"] as? [String: Any])?["createdPerson"] is NSNull)

            let undone = try runCLI(undo, dbPath: path, supportDir: support)
            #expect(undone.code == 0, "\(undone.stdout) \(undone.stderr)")
            let undoneData = try #require(undone.json?["data"] as? [String: Any])
            #expect(undoneData["changed"] as? Bool == true)
            #expect(undoneData["removedPerson"] is NSNull)
            // Jane was kept, so the clear prints its own undo, which names her again.
            #expect((undoneData["undo"] as? String)?.contains(jane) == true)
            #expect(undoneData["undoNote"] is NSNull)
            #expect((undone.json?["meta"] as? [String: Any])?["warnings"] as? [String] == [
                "Person \(jane) was kept, because something else still uses them: another meeting, another label or route of this meeting, "
                    + "a voice print, a rejection, an unplaced name, an address or contact link, or a people merge. "
                    + "The label was changed all the same, and the person keeps their place in this meeting's people.",
            ])
            #expect(try fixture.store.personDisplayNames()[jane] == "Jane Synthetic")
            let rows = try fixture.store.speakerAssignments(meetingID: meetingID)
            #expect(!rows.contains { $0.speakerLabel == "Speaker 1" })
            #expect(rows.contains { $0.speakerLabel == "Speaker 2" && $0.personID == jane && $0.state == .applied })
        }
    }

    @Test("speakers --help exits 0 and prints the help text")
    func helpStillPrints() throws {
        try withSupport { support in
            let result = try runCLI(["--help"], dbPath: support.appendingPathComponent("absent.db").path, supportDir: support)
            #expect(result.code == 0, "\(result.stdout) \(result.stderr)")
            #expect(result.stdout.contains("USAGE") && result.stdout.contains("people") && result.stdout.contains("assign"))
            #expect(result.json == nil)
        }
    }

    @Test("people and show run their commands and print a success envelope with the data")
    func readCommandsPrintTheirEnvelopes() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        let ben = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 1", embedding: fixture.basis(0))
        try fixture.store.confirmSpeaker(meetingID: meetingID, route: .system, label: "Speaker 1", personID: ada)
        try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: ben, score: 0.7)
        try withSupport { support in
            let path = fixture.url.path

            let people = try runCLI(["people"], dbPath: path, supportDir: support)
            #expect(people.code == 0, "\(people.stdout) \(people.stderr)")
            let peopleJSON = try #require(people.json)
            #expect(peopleJSON["ok"] as? Bool == true)
            #expect(peopleJSON["command"] as? String == "muesli-cli speakers people")
            #expect((peopleJSON["meta"] as? [String: Any])?["dbPath"] as? String == path)
            let rows = try #require(peopleJSON["data"] as? [[String: Any]])
            let adaRow = try #require(rows.first { $0["personID"] as? String == ada })
            #expect(adaRow["displayName"] as? String == "Ada Synthetic")
            #expect(adaRow["voiceSamples"] as? Int == 1)
            #expect(adaRow["identifierOnly"] as? Bool == false)
            #expect(rows.contains { $0["personID"] as? String == ben })

            let show = try runCLI(["show", "\(meetingID)"], dbPath: path, supportDir: support)
            #expect(show.code == 0, "\(show.stdout) \(show.stderr)")
            let showJSON = try #require(show.json)
            #expect(showJSON["ok"] as? Bool == true)
            #expect(showJSON["command"] as? String == "muesli-cli speakers show")
            let data = try #require(showJSON["data"] as? [String: Any])
            #expect((data["meetingID"] as? NSNumber)?.int64Value == meetingID)
            #expect(data["title"] as? String == "Synthetic meeting")
            let labels = try #require(data["labels"] as? [[String: Any]])
            #expect(labels.compactMap { $0["label"] as? String } == ["Speaker 1", "Speaker 2"])
            let first = try #require(labels.first)
            #expect(first["personID"] as? String == ada && first["name"] as? String == "Ada Synthetic")
            #expect(first["source"] as? String == "user" && first["locked"] as? Bool == true)
            let suggestion = try #require((labels.last?["suggestions"] as? [[String: Any]])?.first)
            #expect(suggestion["personID"] as? String == ben && suggestion["name"] as? String == "Ben Synthetic")
            #expect(suggestion["confidence"] is String)
        }
    }

    @Test("a write no command takes back prints undo null and says why in data.undoNote, word for word")
    func undoNotePrintsItsText() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ben = try fixture.person(in: meetingID, identifier: "contact:ben", name: "Ben Synthetic")
        try fixture.voiceprint(meetingID: meetingID, label: "Speaker 2", embedding: fixture.basis(1))
        try fixture.suggest(meetingID: meetingID, label: "Speaker 2", personID: ben, score: 0.7)
        let suggestion = "No command restores a suggestion; run `muesli-cli speakers review run` again to propose names."
        try withSupport { support in
            let path = fixture.url.path
            let target = ["assign", "\(meetingID)", "--label", "Speaker 2", "--dry-run", "--person"]

            let named = try runCLI(target + ["Ben Synthetic"], dbPath: path, supportDir: support)
            #expect(named.code == 0, "\(named.stdout) \(named.stderr)")
            let namedData = try #require(named.json?["data"] as? [String: Any])
            #expect(namedData["undo"] is NSNull)
            #expect(namedData["undoNote"] as? String == suggestion)

            let created = try runCLI(target + ["Cleo Synthetic", "--create"], dbPath: path, supportDir: support)
            #expect(created.code == 0, "\(created.stdout) \(created.stderr)")
            let createdData = try #require(created.json?["data"] as? [String: Any])
            #expect(createdData["undo"] is NSNull)
            #expect(createdData["undoNote"] as? String == suggestion
                + " The person this write creates is kept, because no command takes the rest of the write back.")
            #expect(try fixture.store.speakerAssignments(meetingID: meetingID).map(\.state) == [.suggested])
        }
    }

    @Test("assign --create runs as a command, refuses an address without echoing it, and its printed undo removes the person again")
    func createRunsAsACommand() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        try fixture.voiceprint(meetingID: meetingID, embedding: fixture.basis(0))
        let namesBefore = try fixture.store.personDisplayNames()
        try withSupport { support in
            let path = fixture.url.path
            let target = ["assign", "\(meetingID)", "--label", "Speaker 1", "--create", "--person"]

            let address = try runCLI(target + ["cleo@example.invalid"], dbPath: path, supportDir: support)
            try failure(address, exit: 4, code: "invalid_input", command: "muesli-cli speakers assign", dbPath: path)
            #expect(!address.stdout.contains("@") && !address.stderr.contains("@"))
            #expect(try fixture.store.personDisplayNames() == namesBefore)

            let made = try runCLI(target + ["Cleo Synthetic"], dbPath: path, supportDir: support)
            #expect(made.code == 0, "\(made.stdout) \(made.stderr)")
            let data = try #require(made.json?["data"] as? [String: Any])
            let person = try #require(data["createdPerson"] as? [String: Any])
            let personID = try #require(person["personID"] as? String)
            #expect(person["name"] as? String == "Cleo Synthetic")
            #expect(data["removedPerson"] is NSNull)
            #expect(try fixture.store.personDisplayNames()[personID] == "Cleo Synthetic")

            let arguments = try undoArguments(try #require(data["undo"] as? String), path: path, support: support)
            #expect(arguments.first == "clear")
            #expect(arguments.contains("--remove-person") && arguments.contains(personID))
            let undone = try runCLI(arguments, dbPath: path, supportDir: support)
            #expect(undone.code == 0, "\(undone.stdout) \(undone.stderr)")
            let removed = try #require((undone.json?["data"] as? [String: Any])?["removedPerson"] as? [String: Any])
            #expect(removed["personID"] as? String == personID)
            #expect(try fixture.store.personDisplayNames() == namesBefore)
            #expect(try fixture.store.speakerAssignments(meetingID: meetingID).isEmpty)
        }
    }

    @Test("remove-person runs as a command: a dry run, a refusal, not found and the real run each with their exit status and envelope, and no address is echoed")
    func removePersonRunsAsACommand() throws {
        let fixture = try SpeakerCLIFixture()
        let meetingID = try fixture.meeting()
        let ada = try fixture.person(in: meetingID, identifier: "contact:ada", name: "Ada Synthetic")
        // A typed name the app's list then removed from the meeting: only the person and their identifier stay.
        let typed = "manual:synthetic-george"
        let george = try fixture.person(in: meetingID, identifier: typed, name: "George Synthetic")
        try fixture.store.removeMeetingParticipant(meetingID: meetingID, participantIdentifier: typed)
        let address = "x@example.invalid"
        _ = try fixture.person(in: meetingID, identifier: "contact:x", name: address)
        try withSupport { support in
            let path = fixture.url.path
            let command = "muesli-cli speakers remove-person"

            let dry = try runCLI(["remove-person", "George Synthetic", "--dry-run"], dbPath: path, supportDir: support)
            #expect(dry.code == 0, "\(dry.stdout) \(dry.stderr)")
            #expect(dry.json?["ok"] as? Bool == true && dry.json?["command"] as? String == command)
            let dryData = try #require(dry.json?["data"] as? [String: Any])
            #expect(dryData["dryRun"] as? Bool == true && dryData["changed"] as? Bool == true)
            #expect((dryData["removedPerson"] as? [String: Any])?["personID"] as? String == george)
            #expect((dryData["removedPerson"] as? [String: Any])?["name"] as? String == "George Synthetic")
            let identifiers = try #require(dryData["identifiersRemoved"] as? [[String: Any]])
            #expect(identifiers.count == 1 && identifiers.first?["kind"] as? String == "typedName" && identifiers.first?["count"] as? Int == 1)
            #expect(dryData["undo"] is NSNull)
            #expect((dryData["undoNote"] as? String)?.contains("meta.dbPath") == true)
            #expect((dry.json?["meta"] as? [String: Any])?["warnings"] as? [String] == [])
            #expect(try fixture.store.personDisplayNames()[george] == "George Synthetic")

            let inUse = try runCLI(["remove-person", ada], dbPath: path, supportDir: support)
            let refusal = try failure(inUse, exit: 4, code: "invalid_input", command: command, dbPath: path)
            let message = try #require(refusal["message"] as? String)
            #expect(message.contains("meetingPeople 1 (meeting \(meetingID))") && message.contains("contactIdentifier 1"), "\(message)")
            #expect((refusal["fix"] as? String)?.contains("in the app first") == true)
            #expect(!inUse.stdout.contains("contact:ada") && !inUse.stdout.contains("Ada Synthetic"), "\(inUse.stdout)")
            #expect(try fixture.store.personDisplayNames()[ada] == "Ada Synthetic")

            let byAddress = try runCLI(["remove-person", address], dbPath: path, supportDir: support)
            try failure(byAddress, exit: 4, code: "invalid_input", command: command, dbPath: path)
            let unknownAddress = try runCLI(["remove-person", "nobody@example.invalid"], dbPath: path, supportDir: support)
            try failure(unknownAddress, exit: 3, code: "not_found", command: command, dbPath: path)
            let extra = try runCLI(["remove-person", "George Synthetic", "+31 6 8765 4321"], dbPath: path, supportDir: support)
            try failure(extra, exit: 4, code: "invalid_input", command: command, dbPath: path)
            for result in [byAddress, unknownAddress, extra] {
                #expect(!result.stdout.contains("@") && !result.stderr.contains("@"), "\(result.stdout) \(result.stderr)")
                #expect(!result.stdout.contains("8765") && !result.stderr.contains("8765"), "\(result.stdout) \(result.stderr)")
            }

            let unknown = try runCLI(["remove-person", "Nobody Synthetic"], dbPath: path, supportDir: support)
            try failure(unknown, exit: 3, code: "not_found", command: command, dbPath: path)

            let real = try runCLI(["remove-person", george], dbPath: path, supportDir: support)
            #expect(real.code == 0, "\(real.stdout) \(real.stderr)")
            let realData = try #require(real.json?["data"] as? [String: Any])
            #expect(realData["dryRun"] as? Bool == false && realData["changed"] as? Bool == true)
            #expect((realData["removedPerson"] as? [String: Any])?["personID"] as? String == george)
            #expect(realData["undo"] is NSNull && realData["undoNote"] as? String == dryData["undoNote"] as? String)
            #expect(try fixture.store.personDisplayNames()[george] == nil)
            #expect(try fixture.store.personDisplayNames()[ada] == "Ada Synthetic")

            let again = try runCLI(["remove-person", george], dbPath: path, supportDir: support)
            try failure(again, exit: 3, code: "not_found", command: command, dbPath: path)
        }
    }
}
