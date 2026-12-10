// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary CLI Write Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliCLI

/// Stands in for the world around a write: the clock, whether Muesli runs, the wait after a
/// write and the notice to the app. A test sets what a running app does during the wait.
final class DictionaryWriteProbe {
    let now = Date(timeIntervalSince1970: 1_800_000_500)
    var running = false
    var notices = 0
    var waits: [TimeInterval] = []
    /// Runs inside the wait, with the count of waits so far, the way an app save lands during it.
    var duringWait: (Int) -> Void = { _ in }
    var beforeSwap: () -> Void = {}

    var environment: DictionaryWriteEnvironment {
        DictionaryWriteEnvironment(
            now: { self.now },
            isMuesliRunning: { self.running },
            wait: { seconds in
                self.waits.append(seconds)
                self.duringWait(self.waits.count)
            },
            postNotice: { self.notices += 1 },
            beforeSwap: { self.beforeSwap() }
        )
    }
}

@Suite("Dictionary CLI write", .serialized)
struct DictionaryCLIWriteTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func id(_ n: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
    }

    private var words: [CustomWord] {
        [
            CustomWord(id: id(1), word: "zebra", replacement: nil),
            CustomWord(id: id(2), word: "Caivex", replacement: "Caivex", matchingThreshold: 0.92, addedAt: t0, tags: ["Client"]),
            CustomWord(id: id(3), word: "plinth arcade", replacement: nil, addedAt: t0.addingTimeInterval(100)),
        ]
    }

    /// The export file of `words` byte for byte, written out by hand, so a change in the encoder
    /// or in what reaches the file shows here. The encoder ends the file with one newline.
    private var exportedBytes: Data {
        let text = """
        [
          {
            "matching_threshold" : 0.85,
            "word" : "zebra"
          },
          {
            "added_at" : "2027-01-15T08:00:00Z",
            "matching_threshold" : 0.92,
            "replacement" : "Caivex",
            "tags" : [
              "Client"
            ],
            "word" : "Caivex"
          },
          {
            "added_at" : "2027-01-15T08:01:40Z",
            "matching_threshold" : 0.85,
            "word" : "plinth arcade"
          }
        ]
        """
        return Data((text + "\n").utf8)
    }

    private func add(_ fixture: DictionaryCLIFixture, _ probe: DictionaryWriteProbe, _ arguments: [String]) throws -> (DictionaryWritePayload, [String]) {
        try DictionaryAddCommand.parse(arguments + fixture.location).output(environment: probe.environment)
    }

    private func edit(_ fixture: DictionaryCLIFixture, _ probe: DictionaryWriteProbe, _ arguments: [String]) throws -> (DictionaryWritePayload, [String]) {
        try DictionaryEditCommand.parse(arguments + fixture.location).output(environment: probe.environment)
    }

    private func remove(_ fixture: DictionaryCLIFixture, _ probe: DictionaryWriteProbe, _ arguments: [String]) throws -> (DictionaryWritePayload, [String]) {
        try DictionaryRemoveCommand.parse(arguments + fixture.location).output(environment: probe.environment)
    }

    private func importing(_ fixture: DictionaryCLIFixture, _ probe: DictionaryWriteProbe, _ arguments: [String]) throws -> (DictionaryWritePayload, [String]) {
        try DictionaryImportCommand.parse(arguments + fixture.location).output(environment: probe.environment)
    }

    private func export(_ fixture: DictionaryCLIFixture, _ arguments: [String]) throws -> (DictionaryExportPayload, [String]) {
        try DictionaryExportCommand.parse(arguments + fixture.location).output()
    }

    private func cliError(_ body: () throws -> Void) -> CLIError? {
        do {
            try body()
            return nil
        } catch let error as CLIError {
            return error
        } catch {
            Issue.record("expected a CLIError, got \(error)")
            return nil
        }
    }

    private func stored(_ fixture: DictionaryCLIFixture) throws -> [CustomWord] {
        try #require(DictionaryConfigFile.readBack(fixture.configURL))
    }

    /// The value of each other key, read as JSON, so a test sees that a write left them alone.
    private func otherValues(_ fixture: DictionaryCLIFixture) throws -> [String] {
        let object = try #require(try JSONSerialization.jsonObject(with: fixture.configBytes()) as? [String: Any])
        return DictionaryCLIFixture.otherKeys.map { object[$0] as? String ?? "" }
    }

    private func writeFile(_ fixture: DictionaryCLIFixture, _ name: String, _ text: String) throws -> URL {
        let url = fixture.root.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return url
    }

    @Test("add stores a word with a dated backup of the file before it, posts the notice and verifies without a wait when Muesli is closed")
    func addOneWord() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let before = try fixture.configBytes()

        let (payload, _) = try add(fixture, probe, ["Kubernetes", "--replacement", " Kubernetes "])

        #expect(payload.action == "add")
        #expect(payload.written)
        #expect(payload.verified == true)
        #expect(payload.muesliRunning == false)
        #expect(probe.notices == 1)
        #expect(probe.waits.isEmpty)
        #expect(payload.added.map(\.word) == ["Kubernetes"])
        #expect(payload.added.first?.replacement == "Kubernetes")
        #expect(payload.added.first?.thresholdPercent == 85)
        #expect(payload.added.first?.addedAt == CustomWord.addedAtString(from: probe.now))
        #expect(payload.before.map(\.word) == ["zebra", "Caivex", "plinth arcade"])
        #expect(payload.after.map(\.word) == ["zebra", "Caivex", "plinth arcade", "Kubernetes"])
        let backup = URL(fileURLWithPath: try #require(payload.backupPath))
        #expect(backup.deletingLastPathComponent().standardizedFileURL == fixture.root.standardizedFileURL)
        #expect(backup.lastPathComponent.hasPrefix("config-backup-"))
        #expect(try Data(contentsOf: backup) == before)
        #expect(try stored(fixture).map(\.word) == ["zebra", "Caivex", "plinth arcade", "Kubernetes"])
        #expect(try otherValues(fixture) == DictionaryCLIFixture.sentinels)
        #expect(String(decoding: try fixture.configBytes(), as: UTF8.self).contains(#""user_name" : "SENTINEL-USER-0003""#))
    }

    @Test("add takes many words in one write with the typed threshold and the tags spelled as the dictionary spells them")
    func addManyWords() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let names = (1...500).map { String(format: "Quorvantis%03d", $0) }

        let (payload, _) = try add(fixture, probe, names + ["--threshold", "92", "--tag", "client", "--tag", "Infra"])

        #expect(payload.added.count == 500)
        #expect(try fixture.configFiles().count == 2)
        #expect(probe.notices == 1)
        let added = try stored(fixture).dropFirst(3)
        #expect(added.map(\.word) == names)
        #expect(added.allSatisfy { $0.matchingThreshold == 0.92 })
        #expect(added.allSatisfy { $0.tags == ["Client", "Infra"] })
        #expect(added.allSatisfy { $0.addedAt == probe.now })
        #expect(Set(added.map(\.id)).count == 500)
    }

    @Test("a dry run of add, edit, remove and import prints the change and leaves the file and the folder as they were")
    func dryRunsWriteNothing() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let file = try writeFile(fixture, "import.json", #"[{"word": "Nova"}]"#)
        let before = try fixture.configBytes()

        let runs: [(DictionaryWritePayload, Int)] = [
            (try add(fixture, probe, ["Nova", "--dry-run"]).0, 4),
            (try edit(fixture, probe, ["zebra", "--threshold", "90", "--dry-run"]).0, 3),
            (try remove(fixture, probe, ["zebra", "--dry-run"]).0, 2),
            (try importing(fixture, probe, [file.path, "--dry-run"]).0, 4),
        ]

        for (payload, count) in runs {
            #expect(payload.dryRun, "\(payload.action)")
            #expect(!payload.written, "\(payload.action)")
            #expect(payload.changed, "\(payload.action)")
            #expect(payload.backupPath == nil, "\(payload.action)")
            #expect(payload.verified == nil, "\(payload.action)")
            #expect(payload.after.count == count, "\(payload.action)")
        }
        let nova = DictionaryWordRow(id: "", word: "Nova", replacement: nil, thresholdPercent: 85, tags: [], addedAt: CustomWord.addedAtString(from: probe.now))
        for run in [runs[0].0, runs[3].0] {
            #expect(run.added.count == 1, "\(run.action)")
            let row = try #require(run.added.first)
            #expect(UUID(uuidString: row.id) != nil, "\(run.action)")
            #expect(DictionaryWordRow(id: "", word: row.word, replacement: row.replacement, thresholdPercent: row.thresholdPercent, tags: row.tags, addedAt: row.addedAt) == nova, "\(run.action)")
            #expect(run.updated.isEmpty, "\(run.action)")
            #expect(run.removed.isEmpty, "\(run.action)")
        }
        #expect(runs[1].0.added.isEmpty)
        #expect(runs[2].0.added.isEmpty)
        #expect(runs[1].0.updated.first?.after.thresholdPercent == 90)
        #expect(runs[2].0.removed.map(\.word) == ["zebra"])
        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])
        #expect(probe.notices == 0)
    }

    @Test("add refuses a blank word, a word already present by its key, a word given twice and a threshold outside 70 to 95, and writes nothing")
    func addRefusals() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let before = try fixture.configBytes()

        let cases: [(arguments: [String], message: String)] = [
            (["  "], "A word cannot be blank."),
            (["ZEBRA"], "\"ZEBRA\" is already in the dictionary as \"zebra\""),
            (["Plinth   Arcade"], "is already in the dictionary as \"plinth arcade\""),
            (["Nova", "nova"], "\"nova\" is given twice in this command."),
            (["Nova", "--threshold", "69"], "A threshold is 69 percent, outside 70 to 95 percent."),
            (["Nova", "--threshold", "96"], "A threshold is 96 percent, outside 70 to 95 percent."),
            (["Nova", "--tag", " "], "A tag cannot be blank."),
        ]
        for (arguments, message) in cases {
            let error = cliError { _ = try add(fixture, probe, arguments) }
            #expect(error?.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error?.exitCode == 4, "\(arguments)")
            #expect(error?.errorBody.message.contains(message) == true, "\(arguments): \(error?.errorBody.message ?? "")")
        }
        let present = try #require(cliError { _ = try add(fixture, probe, ["ZEBRA"]) })
        #expect(present.errorBody.message.contains(id(1).uuidString))
        #expect(present.errorBody.fix?.contains("dictionary edit") == true)
        let repeated = try #require(cliError { _ = try add(fixture, probe, ["Nova", "nova"]) })
        #expect(repeated.errorBody.message.contains("twice"))
        #expect(repeated.errorBody.message.range(of: "[0-9A-F]{8}-[0-9A-F]{4}", options: .regularExpression) == nil)

        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])
        #expect(probe.notices == 0)
        #expect(try add(fixture, probe, ["Nova", "--threshold", "70", "--dry-run"]).0.added.first?.thresholdPercent == 70)
        #expect(try add(fixture, probe, ["Nova", "--threshold", "95", "--dry-run"]).0.added.first?.thresholdPercent == 95)
    }

    @Test("edit changes the replacement, threshold and tags of one or many words and keeps their ids and added dates")
    func editManyWords() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()

        let (payload, _) = try edit(fixture, probe, ["zebra", id(2).uuidString, "--threshold", "90", "--add-tag", "Food", "--remove-tag", "client"])
        #expect(payload.updated.map(\.before.word) == ["zebra", "Caivex"])
        var current = try stored(fixture)
        #expect(current.map(\.id) == [id(1), id(2), id(3)])
        #expect(current[0].matchingThreshold == 0.90)
        #expect(current[1].matchingThreshold == 0.90)
        #expect(current[0].tags == ["Food"])
        #expect(current[1].tags == ["Food"])
        #expect(current[1].addedAt == t0)
        #expect(current[1].replacement == "Caivex")
        #expect(current[2] == words[2])

        _ = try edit(fixture, probe, ["plinth arcade", "--replacement", "Plinth Arcade"])
        current = try stored(fixture)
        #expect(current[2].replacement == "Plinth Arcade")
        #expect(current[2].addedAt == t0.addingTimeInterval(100))

        _ = try edit(fixture, probe, ["Caivex", "--clear-replacement"])
        current = try stored(fixture)
        #expect(current[1].replacement == nil)
        #expect(current[1].tags == ["Food"])
    }

    @Test("edit renames one word and refuses --rename on two, a rename onto another word, no change and a replacement with its clear")
    func editRenameAndRefusals() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let before = try fixture.configBytes()

        let cases: [(arguments: [String], message: String)] = [
            (["zebra", "Caivex", "--rename", "Okapi"], "--rename changes one word, and 2 were given."),
            (["zebra", "--rename", "CAIVEX"], "\"CAIVEX\" is already in the dictionary as \"Caivex\" (\(id(2).uuidString))."),
            (["zebra", "--rename", "  "], "A word cannot be blank."),
            (["zebra"], "Nothing to change was given."),
            (["zebra", "--replacement", "Zebra", "--clear-replacement"], "--replacement and --clear-replacement cannot be used together."),
            (["zebra", "--threshold", "96"], "A threshold is 96 percent, outside 70 to 95 percent."),
        ]
        for (arguments, message) in cases {
            let error = cliError { _ = try edit(fixture, probe, arguments) }
            #expect(error?.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error?.exitCode == 4, "\(arguments)")
            #expect(error?.errorBody.message.contains(message) == true, "\(arguments): \(error?.errorBody.message ?? "")")
        }
        let two = cliError { _ = try edit(fixture, probe, ["zebra", "Caivex", "--rename", "Okapi"]) }
        #expect(two?.errorBody.message.contains("--rename changes one word") == true)
        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])

        let (payload, _) = try edit(fixture, probe, ["zebra", "--rename", "Zebra Crossing"])
        #expect(payload.updated.first?.after.word == "Zebra Crossing")
        let renamed = try stored(fixture)[0]
        #expect(renamed.id == id(1))
        #expect(renamed.word == "Zebra Crossing")
    }

    @Test("edit --remove-tag takes a tag typed with other case and runs of spaces as the tag it names, and refuses a blank one as --add-tag does")
    func editRemoveTagMatchesTheCanonicalTag() throws {
        let tagged = [
            CustomWord(id: id(1), word: "zebra", replacement: nil, tags: ["Big Client", "Food"]),
            CustomWord(id: id(2), word: "Caivex", replacement: nil, tags: ["Big Client"]),
        ]
        let fixture = try DictionaryCLIFixture(words: tagged)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()

        for tag in ["", "   "] {
            let error = cliError { _ = try edit(fixture, probe, ["zebra", "--remove-tag", tag]) }
            #expect(error?.errorBody.code == "invalid_input", "\"\(tag)\"")
            #expect(error?.exitCode == 4, "\"\(tag)\"")
            #expect(error?.errorBody.message == "A tag cannot be blank.", "\"\(tag)\"")
        }
        #expect(try fixture.configFiles() == ["config.json"])

        let (payload, _) = try edit(fixture, probe, ["zebra", "--remove-tag", " big   CLIENT "])
        #expect(payload.changed)
        #expect(payload.written)
        let current = try stored(fixture)
        #expect(current[0].tags == ["Food"])
        #expect(current[1].tags == ["Big Client"])
    }

    @Test("the help of edit --remove-tag and list --tag says case and runs of spaces are ignored and a blank tag is refused")
    func tagHelpNamesTheMatching() throws {
        let edit = DictionaryEditCommand.helpMessage(columns: 1000)
        #expect(edit.contains("Remove this tag, case and runs of spaces ignored. A blank tag is refused. Repeat for more tags."))
        let list = DictionaryListCommand.helpMessage(columns: 1000)
        #expect(list.contains("Only words with this tag, case and runs of spaces ignored. A blank tag is refused."))
    }

    @Test("list --tag takes a tag typed with other case and runs of spaces as the tag it names, and refuses a blank one as edit does")
    func listTagMatchesTheCanonicalTag() throws {
        let tagged = [
            CustomWord(id: id(1), word: "zebra", replacement: nil, tags: ["Big Client"]),
            CustomWord(id: id(2), word: "Caivex", replacement: nil, tags: ["Client"]),
            CustomWord(id: id(3), word: "plinth arcade", replacement: nil),
        ]
        let fixture = try DictionaryCLIFixture(words: tagged)
        defer { fixture.remove() }
        func list(_ arguments: [String]) throws -> (DictionaryListPayload, [String]) {
            try DictionaryListCommand.parse(arguments + fixture.location).output()
        }

        for (tag, expected) in [(" Client ", ["Caivex"]), ("client", ["Caivex"]), (" big   CLIENT ", ["zebra"])] {
            let (payload, warnings) = try list(["--tag", tag])
            #expect(payload.words.map(\.word) == expected, "\"\(tag)\"")
            #expect(payload.shown == 1, "\"\(tag)\"")
            #expect(warnings.isEmpty, "\"\(tag)\"")
        }
        for tag in ["", "   "] {
            let error = cliError { _ = try list(["--tag", tag]) }
            #expect(error?.errorBody.code == "invalid_input", "\"\(tag)\"")
            #expect(error?.exitCode == 4, "\"\(tag)\"")
            #expect(error?.errorBody.message == "A tag cannot be blank.", "\"\(tag)\"")
        }
    }

    @Test("edit with an unknown id, alone or beside a known word, is not_found with exit 3 and writes nothing")
    func editUnknownIdIsNotFound() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let before = try fixture.configBytes()

        for arguments in [[id(99).uuidString, "--threshold", "90"], ["zebra", id(99).uuidString, "--threshold", "90"]] {
            let error = cliError { _ = try edit(fixture, probe, arguments) }
            #expect(error?.errorBody.code == "not_found", "\(arguments)")
            #expect(error?.exitCode == 3, "\(arguments)")
            #expect(error?.errorBody.message.contains("No dictionary word has the id or text \"\(id(99).uuidString)\"") == true, "\(arguments)")
        }
        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])
        #expect(probe.notices == 0)
    }

    @Test("edit --rename takes two targets that name the same word, by text and by id, as one word")
    func renameOfOneWordNamedTwice() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()

        let (payload, _) = try edit(fixture, probe, ["zebra", id(1).uuidString, "--rename", "Okapi"])

        #expect(payload.updated.map(\.before.word) == ["zebra"])
        #expect(payload.updated.map(\.after.word) == ["Okapi"])
        #expect(try stored(fixture).map(\.word) == ["Okapi", "Caivex", "plinth arcade"])
        #expect(try stored(fixture).first?.id == id(1))
    }

    @Test("remove takes one or many words by id or text, and an unknown word is not_found with nothing written")
    func removeWords() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let before = try fixture.configBytes()

        for arguments in [["Quellmark"], ["zebra", "Quellmark"]] {
            let error = cliError { _ = try remove(fixture, probe, arguments) }
            #expect(error?.errorBody.code == "not_found", "\(arguments)")
            #expect(error?.exitCode == 3, "\(arguments)")
            #expect(error?.errorBody.message == "No dictionary word has the id or text \"Quellmark\".", "\(arguments)")
        }
        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])

        let (payload, _) = try remove(fixture, probe, ["zebra", id(2).uuidString])
        #expect(payload.removed.map(\.word) == ["zebra", "Caivex"])
        #expect(try stored(fixture).map(\.id) == [id(3)])
    }

    @Test("import merges a portable file and an app config file the way the Dictionary screen does and reports its counts")
    func importMerges() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let portable = """
        [
          {"word": "ZEBRA", "replacement": "Zebra"},
          {"word": "Nova"},
          {"word": "Caivex", "replacement": "Caivex", "matching_threshold": 0.92, "tags": ["Client"]},
          {"word": "   "},
          {"word": "Loosely", "matching_threshold": 0.5},
          {"word": "Tightly", "matching_threshold": 0.99}
        ]
        """
        let file = try writeFile(fixture, "portable.json", portable)

        let (payload, _) = try importing(fixture, probe, [file.path])
        let summary = try #require(payload.importSummary)
        #expect(summary.file == file.path)
        #expect(summary.adjustedThresholdCount == 2)
        let counts: [Int] = [summary.addedCount, summary.updatedCount, summary.skippedCount]
        #expect(counts == [3, 1, 2])
        // ZEBRA updates zebra with its spelling and replacement, Caivex is already there as it is,
        // the blank word is skipped, Loosely is clamped up to 70 percent and Tightly down to 95.
        let after = try stored(fixture)
        #expect(after.map(\.word) == ["ZEBRA", "Caivex", "plinth arcade", "Nova", "Loosely", "Tightly"])
        #expect(after.map(\.replacement) == ["Zebra", "Caivex", nil, nil, nil, nil])
        #expect(after.map(\.matchingThreshold) == [0.85, 0.92, 0.85, 0.85, 0.70, 0.95])
        #expect(after.map(\.addedAt) == [nil, t0, t0.addingTimeInterval(100), probe.now, probe.now, probe.now])
        #expect(after.map(\.tags) == [[], ["Client"], [], [], [], []])
        #expect(after.prefix(3).map(\.id) == [id(1), id(2), id(3)])
        #expect(payload.added.map(\.word) == ["Nova", "Loosely", "Tightly"])
        #expect(payload.added.map(\.thresholdPercent) == [85, 70, 95])
        #expect(payload.updated.map(\.before.word) == ["zebra"])
        #expect(payload.updated.map(\.after.word) == ["ZEBRA"])
        #expect(payload.updated.map(\.after.replacement) == ["Zebra"])
        #expect(payload.removed.isEmpty)

        let config = try writeFile(fixture, "other-config.json", #"{"user_name": "someone", "custom_words": [{"id": "00000000-0000-0000-0000-000000000099", "word": "Okapi", "matching_threshold": 0.8}]}"#)
        let (fromConfig, _) = try importing(fixture, probe, [config.path])
        #expect(fromConfig.importSummary?.addedCount == 1)
        #expect(try stored(fixture).last?.word == "Okapi")
        #expect(try stored(fixture).last?.id != id(99))

        let current = try fixture.configBytes()
        let absent = fixture.root.appendingPathComponent("absent.json")
        let missing = cliError { _ = try importing(fixture, probe, [absent.path]) }
        #expect(missing?.errorBody.code == "not_found")
        #expect(missing?.exitCode == 3)
        #expect(missing?.errorBody.message == "No file exists at \(absent.path).")
        let garbage = try writeFile(fixture, "garbage.json", "not json")
        let invalid = cliError { _ = try importing(fixture, probe, [garbage.path]) }
        #expect(invalid?.errorBody.code == "invalid_input")
        #expect(invalid?.exitCode == 4)
        #expect(invalid?.errorBody.message.hasPrefix("garbage.json is not a dictionary file") == true)
        #expect(try fixture.configBytes() == current)
    }

    @Test("export returns the screen's portable array, writes its exact bytes to a new file and never overwrites one")
    func exportWords() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let before = try fixture.configBytes()

        let (inline, _) = try export(fixture, [])
        #expect(inline.count == 3)
        #expect(inline.outputPath == nil)
        #expect(!inline.dryRun)
        #expect(!inline.written)
        #expect(inline.dictionaryState == "stored")
        #expect(!inline.usesBuiltInDefault)
        #expect(inline.words == [
            DictionaryPortableRow(word: "zebra", replacement: nil, matchingThreshold: 0.85, addedAt: nil, tags: nil),
            DictionaryPortableRow(word: "Caivex", replacement: "Caivex", matchingThreshold: 0.92, addedAt: "2027-01-15T08:00:00Z", tags: ["Client"]),
            DictionaryPortableRow(word: "plinth arcade", replacement: nil, matchingThreshold: 0.85, addedAt: "2027-01-15T08:01:40Z", tags: nil),
        ])
        let inlineJSON = try DictionaryCLIFixture.json(inline)
        #expect(!inlineJSON.contains(id(1).uuidString))
        #expect(inlineJSON.contains("matching_threshold"))

        let target = fixture.root.appendingPathComponent("export.json")
        let (dry, _) = try export(fixture, ["--output", target.path, "--dry-run"])
        #expect(!dry.written)
        #expect(dry.dryRun)
        #expect(dry.count == 3)
        #expect(dry.outputPath == target.path)
        #expect(dry.words == inline.words)
        #expect(!FileManager.default.fileExists(atPath: target.path))

        let (written, _) = try export(fixture, ["--output", target.path])
        #expect(written.written)
        #expect(!written.dryRun)
        #expect(written.count == 3)
        #expect(written.outputPath == target.path)
        #expect(written.dictionaryState == "stored")
        #expect(written.words == nil)
        let file = try Data(contentsOf: target)
        #expect(file == exportedBytes, "\(String(decoding: file, as: UTF8.self))")

        let taken = try writeFile(fixture, "taken.json", "keep me")
        let refusal = "A file already exists at \(taken.path), and export never replaces one."
        let error = cliError { _ = try export(fixture, ["--output", taken.path]) }
        #expect(error?.errorBody.code == "invalid_input")
        #expect(error?.exitCode == 4)
        #expect(error?.errorBody.message == refusal)
        let dryOverTaken = cliError { _ = try export(fixture, ["--output", taken.path, "--dry-run"]) }
        #expect(dryOverTaken?.errorBody.code == "invalid_input")
        #expect(dryOverTaken?.errorBody.message == refusal)
        #expect(try String(contentsOf: taken, encoding: .utf8) == "keep me")
        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])
    }

    @Test("with Muesli running a write waits 1.5 seconds and checks the file, and after one app save over it writes once more and verifies")
    func runningAppRetriesOnce() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        probe.running = true

        let (calm, _) = try add(fixture, probe, ["Nova"])
        #expect(calm.verified == true)
        #expect(calm.muesliRunning == true)
        #expect(!calm.retried)
        #expect(calm.retryBackupPath == nil)
        #expect(probe.waits == [1.5])
        #expect(probe.notices == 1)

        let appCopy = try fixture.configBytes()
        let saver = DictionaryWriteProbe()
        saver.running = true
        saver.duringWait = { count in
            if count == 1 { try? appCopy.write(to: fixture.configURL) }
        }
        let (payload, _) = try add(fixture, saver, ["Okapi"])
        #expect(payload.verified == true)
        #expect(payload.retried)
        #expect(payload.retryBackupPath != nil)
        #expect(saver.waits == [1.5, 1.5])
        #expect(saver.notices == 2)
        #expect(try stored(fixture).map(\.word) == ["zebra", "Caivex", "plinth arcade", "Nova", "Okapi"])
    }

    @Test("a second app save over the retry fails with config_overwritten and exit 8, names the backup and says to close Muesli")
    func secondOverwriteFailsLoudly() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let original = try fixture.configBytes()
        let probe = DictionaryWriteProbe()
        probe.running = true
        probe.duringWait = { _ in try? original.write(to: fixture.configURL) }

        let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })
        #expect(error.errorBody.code == "config_overwritten")
        #expect(error.exitCode == 8)
        #expect(error.errorBody.fix == "Close Muesli, then run the command again.")
        #expect(probe.waits == [1.5, 1.5])
        let backups = try fixture.configFiles().filter { $0.hasPrefix("config-backup-") }
        #expect(backups.count == 2)
        let first = try #require(backups.first { !$0.hasSuffix("-2.json") })
        #expect(error.errorBody.message.contains(first))
        let retry = try #require(backups.first { $0.hasSuffix("-2.json") })
        #expect(error.errorBody.message.contains(retry))
        #expect(try Data(contentsOf: fixture.root.appendingPathComponent(first)) == original)
    }

    @Test("a file changed between the read and the swap stops with config_changed and exit 7 and keeps the other writer's file")
    func changedFileStops() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let other = Data(#"{"user_name": "changed elsewhere", "custom_words": []}"#.utf8)
        probe.beforeSwap = { try? other.write(to: fixture.configURL) }

        let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })
        #expect(error.errorBody.code == "config_changed")
        #expect(error.exitCode == 7)
        #expect(error.errorBody.message == "config.json changed after it was read, so nothing was written.")
        #expect(try fixture.configBytes() == other)
        #expect(try fixture.configFiles() == ["config.json"])
        #expect(probe.notices == 0)
    }

    @Test("a config without the key stores the built-in default with the change, and an unreadable dictionary refuses every write")
    func defaultAndUnreadableDictionary() throws {
        let absent = try DictionaryCLIFixture()
        defer { absent.remove() }
        let probe = DictionaryWriteProbe()
        let (dry, dryWarnings) = try add(absent, probe, ["Nova", "--dry-run"])
        #expect(dry.usesBuiltInDefault)
        #expect(dry.dictionaryState == "absentKey")
        #expect(dryWarnings.contains { $0.contains("The first dictionary write stores them") })
        let (payload, warnings) = try add(absent, probe, ["Nova"])
        #expect(!payload.usesBuiltInDefault)
        #expect(payload.dictionaryState == "stored")
        #expect(payload.added.map(\.word) == ["Nova"])
        #expect(try stored(absent).map(\.word) == ["muesli", "Nova"])
        #expect(warnings.contains { $0.contains("built-in default words") && $0.contains("now stored") })
        #expect(!warnings.contains { $0.contains("The first dictionary write stores them") })

        let unreadable = try DictionaryCLIFixture(rawWords: "42")
        defer { unreadable.remove() }
        let before = try unreadable.configBytes()
        let file = try writeFile(unreadable, "import.json", #"[{"word": "Nova"}]"#)
        let attempts: [() throws -> Void] = [
            { _ = try add(unreadable, probe, ["Nova"]) },
            { _ = try edit(unreadable, probe, ["zebra", "--threshold", "90"]) },
            { _ = try remove(unreadable, probe, ["zebra"]) },
            { _ = try importing(unreadable, probe, [file.path]) },
        ]
        for (index, attempt) in attempts.enumerated() {
            let error = cliError(attempt)
            #expect(error?.errorBody.code == "invalid_input", "\(index)")
            #expect(error?.exitCode == 4, "\(index)")
            #expect(error?.errorBody.message == "The dictionary stored in config.json cannot be read, so Muesli shows its built-in default instead.", "\(index)")
            #expect(error?.errorBody.fix?.contains("No dictionary write runs until then.") == true, "\(index)")
        }
        #expect(try unreadable.configBytes() == before)
        #expect(try unreadable.configFiles() == ["config.json"])
    }

    @Test("a backup copied over config.json brings back the words from before the write")
    func backupRestores() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()

        let (payload, _) = try remove(fixture, probe, ["zebra", "Caivex"])
        #expect(try stored(fixture).map(\.id) == [id(3)])
        let backup = URL(fileURLWithPath: try #require(payload.backupPath))
        try FileManager.default.removeItem(at: fixture.configURL)
        try FileManager.default.copyItem(at: backup, to: fixture.configURL)

        let (listed, _) = try DictionaryListCommand.parse(["--sort", "oldest"] + fixture.location).output()
        #expect(Set(listed.words.map(\.id)) == Set([id(1), id(2), id(3)].map(\.uuidString)))
    }

    @Test("no write command prints another config key or its value")
    func writeOutputsHoldNoOtherKey() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let file = try writeFile(fixture, "import.json", #"[{"word": "Nova"}]"#)

        var outputs: [String] = []
        func record<T: Encodable>(_ result: (T, [String])) throws {
            outputs += [try DictionaryCLIFixture.json(result.0)] + result.1
        }
        try record(try add(fixture, probe, ["Okapi", "--dry-run"]))
        try record(try add(fixture, probe, ["Okapi"]))
        try record(try edit(fixture, probe, ["Okapi", "--threshold", "80"]))
        try record(try importing(fixture, probe, [file.path]))
        try record(try remove(fixture, probe, ["Okapi"]))
        try record(try export(fixture, []))
        if let error = cliError({ _ = try add(fixture, probe, ["zebra"]) }) {
            outputs.append(try DictionaryCLIFixture.failureJSON(error, command: "muesli-cli dictionary add"))
        }

        // The failures that come after a read of the file: a file changed before the swap, an
        // app save over both writes, and a file that cannot be read back after the retry.
        var codes: [String] = []
        func recordFailure(_ probe: DictionaryWriteProbe, _ word: String) throws {
            let error = try #require(cliError { _ = try add(fixture, probe, [word]) })
            codes.append(error.errorBody.code)
            outputs.append(try DictionaryCLIFixture.failureJSON(error, command: "muesli-cli dictionary add"))
        }
        let current = try fixture.configBytes()
        let changing = DictionaryWriteProbe()
        changing.beforeSwap = {
            guard let snapshot = try? DictionaryConfigFile.read(fixture.configURL),
                  let saved = try? DictionaryConfigFile.render(snapshot.words + [CustomWord(word: "Quillmere", replacement: nil)], over: snapshot) else { return }
            try? saved.bytes.write(to: fixture.configURL)
        }
        try recordFailure(changing, "Brindlewood")
        try current.write(to: fixture.configURL)
        let overwriting = DictionaryWriteProbe()
        overwriting.running = true
        overwriting.duringWait = { _ in try? current.write(to: fixture.configURL) }
        try recordFailure(overwriting, "Brindlewood")
        try current.write(to: fixture.configURL)
        let breaking = DictionaryWriteProbe()
        breaking.running = true
        breaking.duringWait = { count in
            let text = count == 1 ? String(decoding: current, as: UTF8.self) : "{\"user_name\": \"SENTINEL-USER-0003\", \"custom_words\": 42}"
            try? Data(text.utf8).write(to: fixture.configURL)
        }
        try recordFailure(breaking, "Brindlewood")
        #expect(codes == ["config_changed", "config_overwritten", "invalid_input"])

        #expect(outputs.count >= 10)
        for output in outputs {
            for secret in DictionaryCLIFixture.sentinels + DictionaryCLIFixture.otherKeys {
                #expect(!output.contains(secret), "\(secret)")
            }
        }
    }

    @Test("an app save that keeps this change and adds a word of its own is confirmed without a retry, and the word stays")
    func appSaveKeepingTheChangeIsConfirmed() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        probe.running = true
        probe.duringWait = { _ in
            guard var current = DictionaryConfigFile.readBack(fixture.configURL),
                  let snapshot = try? DictionaryConfigFile.read(fixture.configURL) else { return }
            current.append(CustomWord(word: "Quillmere", replacement: nil))
            _ = try? DictionaryConfigFile.write(current, over: snapshot)
        }

        let (payload, _) = try add(fixture, probe, ["Nova"])

        #expect(payload.verified == true)
        #expect(!payload.retried)
        #expect(probe.waits == [1.5])
        #expect(try stored(fixture).map(\.word) == ["zebra", "Caivex", "plinth arcade", "Nova", "Quillmere"])
    }

    @Test("a retry whose change no longer applies reports that refusal instead of config_overwritten")
    func retryReportsItsOwnRefusal() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let original = try fixture.configBytes()
        let probe = DictionaryWriteProbe()
        probe.running = true
        probe.duringWait = { count in
            guard count == 1 else { return }
            try? original.write(to: fixture.configURL)
            // The app saves without a backup of its own, so the only backup is the command's.
            guard let snapshot = try? DictionaryConfigFile.read(fixture.configURL),
                  let saved = try? DictionaryConfigFile.render(snapshot.words + [CustomWord(word: "nova", replacement: "Nova")], over: snapshot) else { return }
            try? saved.bytes.write(to: fixture.configURL)
        }

        let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })
        #expect(error.errorBody.code == "invalid_input")
        #expect(error.exitCode == 4)
        #expect(error.errorBody.message.contains("already in the dictionary"))
        let backups = try fixture.configFiles().filter { $0.hasPrefix("config-backup-") }
        #expect(backups.count == 1)
        let backup = try #require(backups.first)
        #expect(error.errorBody.message.contains("written to config.json once"))
        #expect(error.errorBody.message.contains(backup))
        #expect(error.errorBody.message.contains(fixture.root.path))
    }

    @Test("a second write that finds the file changed is config_changed with exit 7 and says the first write landed, naming its backup")
    func retryWriteFailureNamesTheFirstBackup() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let original = try fixture.configBytes()
        let other = Data(#"{"user_name": "changed elsewhere", "custom_words": []}"#.utf8)
        let probe = DictionaryWriteProbe()
        probe.running = true
        var swaps = 0
        probe.beforeSwap = {
            swaps += 1
            if swaps == 2 { try? other.write(to: fixture.configURL) }
        }
        probe.duringWait = { count in
            if count == 1 { try? original.write(to: fixture.configURL) }
        }

        let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })

        #expect(swaps == 2)
        #expect(error.errorBody.code == "config_changed")
        #expect(error.exitCode == 7)
        let backups = try fixture.configFiles().filter { $0.hasPrefix("config-backup-") }
        #expect(backups.count == 1)
        let backup = try #require(backups.first)
        #expect(error.errorBody.message.contains("written to config.json once"))
        #expect(error.errorBody.message.contains(backup))
        #expect(try Data(contentsOf: fixture.root.appendingPathComponent(backup)) == original)
        #expect(try fixture.configBytes() == other)
    }

    @Test("a file that cannot be read back after the first write is not reported as a Muesli save and names the first backup")
    func unreadableReReadNamesTheFirstBackup() throws {
        for unreadable in ["not json", #"{"custom_words": 42}"#] {
            let fixture = try DictionaryCLIFixture(words: words)
            defer { fixture.remove() }
            let original = try fixture.configBytes()
            let probe = DictionaryWriteProbe()
            probe.running = true
            probe.duringWait = { count in
                if count == 1 { try? Data(unreadable.utf8).write(to: fixture.configURL) }
            }

            let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })

            #expect(error.errorBody.code == "invalid_input", "\(unreadable)")
            #expect(error.exitCode == 4, "\(unreadable)")
            #expect(!error.errorBody.message.contains("Muesli saved its own copy"), "\(unreadable)")
            #expect(error.errorBody.message.contains("could not be read back"), "\(unreadable)")
            let backups = try fixture.configFiles().filter { $0.hasPrefix("config-backup-") }
            #expect(backups.count == 1, "\(unreadable)")
            let backup = try #require(backups.first)
            #expect(error.errorBody.message.contains(backup), "\(unreadable)")
            #expect(try Data(contentsOf: fixture.root.appendingPathComponent(backup)) == original, "\(unreadable)")
            #expect(probe.waits == [1.5], "\(unreadable)")
        }
    }

    @Test("a second write that fails after making its own backup names both backups")
    func failedRetryWriteNamesItsOwnBackup() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let original = try fixture.configBytes()
        let probe = DictionaryWriteProbe()
        probe.running = true
        var swaps = 0
        // Taking the temporary file away just before the second swap makes the swap fail after
        // the write has made its backup, which is how a failed rename of config.json goes.
        probe.beforeSwap = {
            swaps += 1
            guard swaps == 2 else { return }
            for name in (try? FileManager.default.contentsOfDirectory(atPath: fixture.root.path)) ?? [] where name.hasSuffix(".tmp") {
                try? FileManager.default.removeItem(at: fixture.root.appendingPathComponent(name))
            }
        }
        probe.duringWait = { count in
            if count == 1 { try? original.write(to: fixture.configURL) }
        }

        let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })

        #expect(swaps == 2)
        #expect(error.errorBody.code == "invalid_input")
        #expect(error.exitCode == 4)
        #expect(error.errorBody.message.contains("written to config.json once"))
        #expect(error.errorBody.message.contains("The second write failed"))
        let backups = try fixture.configFiles().filter { $0.hasPrefix("config-backup-") }
        #expect(backups.count == 2)
        let first = try #require(backups.first { !$0.hasSuffix("-2.json") })
        let retry = try #require(backups.first { $0.hasSuffix("-2.json") })
        #expect(error.errorBody.message.contains(first))
        #expect(error.errorBody.message.contains(retry))
        #expect(try Data(contentsOf: fixture.root.appendingPathComponent(first)) == original)
        #expect(try Data(contentsOf: fixture.root.appendingPathComponent(retry)) == original)
    }

    @Test("a file that cannot be read back after the retry is not reported as a Muesli save and names both backups")
    func unreadableAfterRetryNamesBothBackups() throws {
        for unreadable in ["not json", #"{"custom_words": 42}"#] {
            let fixture = try DictionaryCLIFixture(words: words)
            defer { fixture.remove() }
            let original = try fixture.configBytes()
            let probe = DictionaryWriteProbe()
            probe.running = true
            probe.duringWait = { count in
                let bytes = count == 1 ? original : Data(unreadable.utf8)
                try? bytes.write(to: fixture.configURL)
            }

            let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })

            #expect(error.errorBody.code == "invalid_input", "\(unreadable)")
            #expect(error.exitCode == 4, "\(unreadable)")
            #expect(!error.errorBody.message.contains("Muesli saved its own copy"), "\(unreadable)")
            #expect(error.errorBody.message.contains("could not be read back"), "\(unreadable)")
            #expect(probe.waits == [1.5, 1.5], "\(unreadable)")
            let backups = try fixture.configFiles().filter { $0.hasPrefix("config-backup-") }
            #expect(backups.count == 2, "\(unreadable)")
            for backup in backups { #expect(error.errorBody.message.contains(backup), "\(unreadable) \(backup)") }
            #expect(error.errorBody.message.contains(fixture.root.path), "\(unreadable)")
        }
    }

    @Test("when config.json is a link, config_overwritten names the folder of the file it points to, where the backups are")
    func lostNamesTheFolderOfALinkedConfig() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let elsewhere = fixture.root.appendingPathComponent("elsewhere", isDirectory: true)
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        let real = elsewhere.appendingPathComponent("real-settings.json")
        try FileManager.default.moveItem(at: fixture.configURL, to: real)
        try FileManager.default.createSymbolicLink(at: fixture.configURL, withDestinationURL: real)
        let original = try Data(contentsOf: real)
        let probe = DictionaryWriteProbe()
        probe.running = true
        probe.duringWait = { _ in try? original.write(to: real) }

        let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })

        #expect(error.errorBody.code == "config_overwritten")
        #expect(error.exitCode == 8)
        let backups = try FileManager.default.contentsOfDirectory(atPath: elsewhere.path).filter { $0.hasPrefix("config-backup-") }
        #expect(backups.count == 2)
        #expect(try fixture.configFiles() == ["config.json"])
        #expect(error.errorBody.message.contains("in \(elsewhere.path)."))
        #expect(!error.errorBody.message.contains("beside config.json"))
        for backup in backups { #expect(error.errorBody.message.contains(backup)) }
    }

    @Test("a retried import reports the counts of the merge it wrote the second time")
    func importRetryReportsTheSecondMerge() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let original = try fixture.configBytes()
        let file = try writeFile(fixture, "import.json", #"[{"word": "Okapi"}, {"word": "Quillmere"}]"#)
        let probe = DictionaryWriteProbe()
        probe.running = true
        probe.duringWait = { count in
            guard count == 1 else { return }
            try? original.write(to: fixture.configURL)
            guard let snapshot = try? DictionaryConfigFile.read(fixture.configURL) else { return }
            _ = try? DictionaryConfigFile.write(snapshot.words + [CustomWord(word: "Quillmere", replacement: nil)], over: snapshot)
        }

        let (payload, _) = try importing(fixture, probe, [file.path])

        #expect(payload.retried)
        #expect(payload.verified == true)
        let summary = try #require(payload.importSummary)
        let counts: [Int] = [summary.addedCount, summary.updatedCount, summary.skippedCount]
        #expect(counts == [1, 0, 1])
        #expect(payload.added.map(\.word) == ["Okapi"])
        #expect(try stored(fixture).map(\.word) == ["zebra", "Caivex", "plinth arcade", "Quillmere", "Okapi"])
    }

    @Test("export refuses to write a file from an unreadable dictionary, dry run or not, and returns the default words flagged without --output")
    func exportRefusesAnUnreadableDictionaryFile() throws {
        let unreadable = try DictionaryCLIFixture(rawWords: "42")
        defer { unreadable.remove() }
        let probe = DictionaryWriteProbe()
        let target = unreadable.root.appendingPathComponent("export.json")
        let writeRefusal = try #require(cliError { _ = try add(unreadable, probe, ["Nova"]) })

        for arguments in [["--output", target.path], ["--output", target.path, "--dry-run"]] {
            let error = try #require(cliError { _ = try export(unreadable, arguments) })
            #expect(error.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error.exitCode == 4, "\(arguments)")
            #expect(error.errorBody.message == writeRefusal.errorBody.message, "\(arguments)")
            #expect(error.errorBody.fix == writeRefusal.errorBody.fix, "\(arguments)")
        }
        #expect(!FileManager.default.fileExists(atPath: target.path))

        let (inline, warnings) = try export(unreadable, [])
        #expect(inline.words?.map(\.word) == ["muesli"])
        #expect(inline.dictionaryState == "undecodable")
        #expect(inline.usesBuiltInDefault)
        #expect(warnings.contains { $0.contains("cannot be read") })
    }

    @Test("a dry run of export refuses an output whose folder is missing, is a file or cannot be written, as the real run does")
    func exportDryRunChecksTheFolder() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        let locked = fixture.root.appendingPathComponent("locked", isDirectory: true)
        try FileManager.default.createDirectory(at: locked, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: locked.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked.path)
            fixture.remove()
        }
        let plain = try writeFile(fixture, "plain.txt", "keep me")

        let cases: [(target: URL, reason: String)] = [
            (fixture.root.appendingPathComponent("no-such-folder/export.json"), "No such file or directory"),
            (plain.appendingPathComponent("export.json"), "Not a directory"),
            (locked.appendingPathComponent("export.json"), "Permission denied"),
        ]
        for (target, reason) in cases {
            let real = try #require(cliError { _ = try export(fixture, ["--output", target.path]) }, "\(target.path)")
            let dry = try #require(cliError { _ = try export(fixture, ["--output", target.path, "--dry-run"]) }, "\(target.path)")
            #expect(real.errorBody.message == "export.json could not be written: \(reason)", "\(target.path)")
            #expect(dry.errorBody.code == "invalid_input", "\(target.path)")
            #expect(dry.exitCode == 4, "\(target.path)")
            #expect(dry.errorBody.message == real.errorBody.message, "\(target.path)")
            #expect(dry.errorBody.fix == real.errorBody.fix, "\(target.path)")
            #expect(!FileManager.default.fileExists(atPath: target.path), "\(target.path)")
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: locked.path).isEmpty)
        #expect(try String(contentsOf: plain, encoding: .utf8) == "keep me")
    }

    @Test("a dry run of export refuses a link that points nowhere and a file name longer than the volume allows, as the real run does")
    func exportDryRunRefusesWhatTheMoveRefuses() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let folder = fixture.root.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let dangling = folder.appendingPathComponent("dangling.json")
        let nowhere = folder.appendingPathComponent("nowhere.json")
        try FileManager.default.createSymbolicLink(atPath: dangling.path, withDestinationPath: nowhere.path)
        let longName = String(repeating: "n", count: 251) + ".json"
        #expect(longName.utf8.count == 256)
        let long = folder.appendingPathComponent(longName)

        let cases: [(target: URL, message: String)] = [
            (dangling, "A file already exists at \(dangling.path), and export never replaces one."),
            (long, "\(longName) could not be written: File name too long"),
        ]
        for (target, message) in cases {
            let real = try #require(cliError { _ = try export(fixture, ["--output", target.path]) }, "\(target.lastPathComponent)")
            let dry = try #require(cliError { _ = try export(fixture, ["--output", target.path, "--dry-run"]) }, "\(target.lastPathComponent)")
            #expect(real.errorBody.message == message, "\(target.lastPathComponent)")
            #expect(dry.errorBody.code == "invalid_input", "\(target.lastPathComponent)")
            #expect(dry.exitCode == 4, "\(target.lastPathComponent)")
            #expect(dry.errorBody.message == real.errorBody.message, "\(target.lastPathComponent)")
            #expect(dry.errorBody.fix == real.errorBody.fix, "\(target.lastPathComponent)")
        }
        #expect(try FileManager.default.destinationOfSymbolicLink(atPath: dangling.path) == nowhere.path)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["dangling.json"])
    }

    @Test("export to a folder says it is a folder and names a file path inside it, dry run or not, and when a folder appears during the write")
    func exportToAFolderSaysSo() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let folder = fixture.root.appendingPathComponent("exports", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        for arguments in [["--output", folder.path], ["--output", folder.path, "--dry-run"]] {
            let error = try #require(cliError { _ = try export(fixture, arguments) }, "\(arguments)")
            #expect(error.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error.exitCode == 4, "\(arguments)")
            #expect(error.errorBody.message == "\(folder.path) is a folder, and export writes a file.", "\(arguments)")
            #expect(error.errorBody.fix == "Pass --output with a file path inside it, such as \(folder.appendingPathComponent("dictionary.json").path).", "\(arguments)")
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)

        let raced = fixture.root.appendingPathComponent("raced")
        let error = try #require(cliError {
            _ = try DictionaryCLI.export(context: fixture.context, output: raced.path, dryRun: false, beforeMove: {
                try? FileManager.default.createDirectory(at: raced, withIntermediateDirectories: false)
            })
        })
        #expect(error.errorBody.code == "invalid_input")
        #expect(error.errorBody.message == "\(raced.path) is a folder, and export writes a file.")
        // The temporary file is written beside the output, so one a failed move kept would show
        // in the parent folder, and never in the folder that appeared.
        #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.root.path).sorted() == ["config.json", "exports", "raced"])
    }

    @Test("export moves a complete temporary file into place only when no file is there, and leaves no temporary file")
    func exportMovesACompleteFileIntoPlace() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let folder = fixture.root.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let target = folder.appendingPathComponent("export.json")
        var targetExisted = true
        var pending: [String] = []
        var pendingBytes: Data?

        let (payload, _) = try DictionaryCLI.export(context: fixture.context, output: target.path, dryRun: false, beforeMove: {
            targetExisted = FileManager.default.fileExists(atPath: target.path)
            pending = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            pendingBytes = pending.first.flatMap { try? Data(contentsOf: folder.appendingPathComponent($0)) }
        })

        #expect(payload.written)
        #expect(!targetExisted)
        #expect(pending.count == 1)
        #expect(pending.first != "export.json")
        #expect(pendingBytes == exportedBytes)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["export.json"])

        let raced = folder.appendingPathComponent("raced.json")
        let error = cliError {
            _ = try DictionaryCLI.export(context: fixture.context, output: raced.path, dryRun: false, beforeMove: {
                try? Data("keep me".utf8).write(to: raced)
            })
        }
        #expect(error?.errorBody.code == "invalid_input")
        #expect(error?.exitCode == 4)
        #expect(error?.errorBody.message == "A file already exists at \(raced.path), and export never replaces one.")
        #expect(try String(contentsOf: raced, encoding: .utf8) == "keep me")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["export.json", "raced.json"])
    }

    @Test("export on a volume without the exclusive move links the file into place, and still never replaces one")
    func exportWithoutExclusiveMoveLinks() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let folder = fixture.root.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let target = folder.appendingPathComponent("export.json")
        var moves = 0
        let unsupported: (String, String) -> Int32 = { _, _ in
            moves += 1
            return ENOTSUP
        }
        var pendingBytes: Data?

        let (payload, _) = try DictionaryCLI.export(context: fixture.context, output: target.path, dryRun: false, beforeMove: {
            pendingBytes = (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.first.flatMap { try? Data(contentsOf: folder.appendingPathComponent($0)) }
        }, moveExclusively: unsupported)

        #expect(moves == 1)
        #expect(payload.written)
        #expect(payload.outputPath == target.path)
        let bytes = try Data(contentsOf: target)
        #expect(bytes == pendingBytes)
        #expect(try JSONSerialization.jsonObject(with: bytes) is [[String: Any]])
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == ["export.json"])

        let raced = folder.appendingPathComponent("raced.json")
        let error = cliError {
            _ = try DictionaryCLI.export(context: fixture.context, output: raced.path, dryRun: false, beforeMove: {
                try? Data("keep me".utf8).write(to: raced)
            }, moveExclusively: unsupported)
        }
        #expect(error?.errorBody.code == "invalid_input")
        #expect(error?.errorBody.message == "A file already exists at \(raced.path), and export never replaces one.")
        #expect(try String(contentsOf: raced, encoding: .utf8) == "keep me")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["export.json", "raced.json"])
    }

    @Test("export on a volume with neither the exclusive move nor hard links creates the file exclusively, and still never replaces one")
    func exportWithoutMoveOrLinkCreatesTheFile() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let folder = fixture.root.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let moved = folder.appendingPathComponent("moved.json")
        _ = try DictionaryCLI.export(context: fixture.context, output: moved.path, dryRun: false)
        let movedMode = try FileManager.default.attributesOfItem(atPath: moved.path)[.posixPermissions] as? Int
        let unsupported: (String, String) -> Int32 = { _, _ in ENOTSUP }

        // A volume without hard links answers ENOTSUP or EPERM, as link(2) allows both.
        for (name, linkCode) in [("enotsup.json", ENOTSUP), ("eperm.json", EPERM)] {
            let target = folder.appendingPathComponent(name)
            var links = 0
            let (payload, _) = try DictionaryCLI.export(context: fixture.context, output: target.path, dryRun: false, moveExclusively: unsupported, hardLink: { _, _ in
                links += 1
                return linkCode
            })
            #expect(links == 1, "\(name)")
            #expect(payload.written, "\(name)")
            #expect(try Data(contentsOf: target) == exportedBytes, "\(name)")
            let mode = try FileManager.default.attributesOfItem(atPath: target.path)[.posixPermissions] as? Int
            #expect(mode == movedMode, "\(name)")
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["enotsup.json", "eperm.json", "moved.json"])

        let raced = folder.appendingPathComponent("raced.json")
        let error = cliError {
            _ = try DictionaryCLI.export(context: fixture.context, output: raced.path, dryRun: false, beforeMove: {
                try? Data("keep me".utf8).write(to: raced)
            }, moveExclusively: unsupported, hardLink: { _, _ in ENOTSUP })
        }
        #expect(error?.errorBody.code == "invalid_input")
        #expect(error?.errorBody.message == "A file already exists at \(raced.path), and export never replaces one.")
        #expect(try String(contentsOf: raced, encoding: .utf8) == "keep me")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == ["enotsup.json", "eperm.json", "moved.json", "raced.json"])
    }

    @Test("export writes a file whose name is as long as the volume allows, and leaves no temporary file")
    func exportTakesTheLongestFileName() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let folder = fixture.root.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = String(repeating: "n", count: 250) + ".json"
        #expect(name.utf8.count == 255)
        let target = folder.appendingPathComponent(name)

        let (payload, _) = try DictionaryCLI.export(context: fixture.context, output: target.path, dryRun: false)

        #expect(payload.written)
        #expect(try Data(contentsOf: target) == exportedBytes)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [name])
    }

    @Test("a retry reports only this command's change and keeps the word the app saved meanwhile")
    func retryReportsOnlyItsOwnChange() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let original = try fixture.configBytes()
        let probe = DictionaryWriteProbe()
        probe.running = true
        probe.duringWait = { count in
            guard count == 1 else { return }
            try? original.write(to: fixture.configURL)
            guard let snapshot = try? DictionaryConfigFile.read(fixture.configURL) else { return }
            _ = try? DictionaryConfigFile.write(snapshot.words + [CustomWord(word: "Quillmere", replacement: nil)], over: snapshot)
        }

        let (payload, _) = try add(fixture, probe, ["Okapi"])

        #expect(payload.retried)
        #expect(payload.verified == true)
        #expect(payload.added.map(\.word) == ["Okapi"])
        #expect(payload.before.map(\.word) == ["zebra", "Caivex", "plinth arcade", "Quillmere"])
        #expect(try stored(fixture).map(\.word) == ["zebra", "Caivex", "plinth arcade", "Quillmere", "Okapi"])
    }

    @Test("a retry of an import merges the file as it was read before the first write")
    func importRetryUsesTheFirstRead() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let original = try fixture.configBytes()
        let file = try writeFile(fixture, "import.json", #"[{"word": "Okapi"}]"#)
        let probe = DictionaryWriteProbe()
        probe.running = true
        probe.duringWait = { count in
            guard count == 1 else { return }
            try? original.write(to: fixture.configURL)
            try? Data("[]".utf8).write(to: file)
        }

        let (payload, _) = try importing(fixture, probe, [file.path])

        #expect(payload.retried)
        #expect(payload.verified == true)
        #expect(try stored(fixture).last?.word == "Okapi")
    }

    @Test("a command that changes nothing writes nothing, makes no backup, posts no notice and says so in words that fit every such command")
    func noChangeWritesNothing() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let before = try fixture.configBytes()
        let unchanged = try writeFile(fixture, "unchanged.json", #"[{"word": "Caivex", "replacement": "Caivex", "matching_threshold": 0.92, "tags": ["Client"]}]"#)

        // A threshold the word has, a tag no chosen word carries and an import of a word as it is
        // all change nothing, and none of them is a dictionary that already holds something.
        let runs: [(name: String, run: () throws -> (DictionaryWritePayload, [String]))] = [
            ("threshold", { try self.edit(fixture, probe, ["zebra", "--threshold", "85"]) }),
            ("remove-tag", { try self.edit(fixture, probe, ["zebra", "--remove-tag", "nosuchtag"]) }),
            ("import", { try self.importing(fixture, probe, [unchanged.path]) }),
        ]
        for (name, run) in runs {
            let (payload, warnings) = try run()
            #expect(!payload.changed, "\(name)")
            #expect(!payload.written, "\(name)")
            #expect(payload.backupPath == nil, "\(name)")
            #expect(warnings == ["This changes no word, so nothing was written."], "\(name)")
        }
        #expect(probe.notices == 0)
        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])
    }

    @Test("a file that loses custom_words after the retry is reported as a read problem, and a value that does not decode still says to restore a backup")
    func readableAfterRetryIsNotBlamedOnTheStoredDictionary() throws {
        let cases: [(written: String, fix: String)] = [
            (#"{"user_name": "someone"}"#, "Check that this user can read and write config.json and its folder."),
            (#"{"custom_words": 42}"#, "Restore a config-backup file beside config.json, or correct custom_words by hand. No dictionary write runs until then."),
        ]
        for (written, fix) in cases {
            let fixture = try DictionaryCLIFixture(words: words)
            defer { fixture.remove() }
            let original = try fixture.configBytes()
            let probe = DictionaryWriteProbe()
            probe.running = true
            probe.duringWait = { count in
                let bytes = count == 1 ? original : Data(written.utf8)
                try? bytes.write(to: fixture.configURL)
            }

            let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })

            #expect(error.errorBody.code == "invalid_input", "\(written)")
            #expect(error.exitCode == 4, "\(written)")
            #expect(error.errorBody.message.contains("could not be read back to check the change"), "\(written)")
            #expect(error.errorBody.fix == fix, "\(written)")
            let blamesTheValue = error.errorBody.message.contains("Muesli shows its built-in default instead")
            #expect(blamesTheValue == fix.hasPrefix("Restore"), "\(written)")
        }
    }

    @Test("a dry run of export refuses a full path as long as the system allows, as the real run does, and takes one byte less")
    func exportDryRunRefusesAPathTooLong() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        // The folder of the fixture sits behind the /var link, which the system adds to the
        // length it checks, so the test builds on the resolved path to hit the limit exactly.
        let resolved = try #require(realpath(fixture.root.path, nil))
        defer { free(resolved) }
        var folder = URL(fileURLWithPath: String(cString: resolved), isDirectory: true)
        for letter in ["a", "b", "c", "d"] {
            folder.appendPathComponent(String(repeating: letter, count: 200), isDirectory: true)
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        func target(length: Int) -> URL {
            let nameLength = length - folder.path.utf8.count - 1
            return folder.appendingPathComponent(String(repeating: "p", count: nameLength - 5) + ".json")
        }
        let tooLong = target(length: Int(PATH_MAX))
        #expect(tooLong.path.utf8.count == Int(PATH_MAX))
        #expect(tooLong.lastPathComponent.utf8.count < Int(NAME_MAX))

        let real = try #require(cliError { _ = try export(fixture, ["--output", tooLong.path]) })
        let dry = try #require(cliError { _ = try export(fixture, ["--output", tooLong.path, "--dry-run"]) })
        #expect(real.errorBody.message == "\(tooLong.lastPathComponent) could not be written: File name too long")
        #expect(dry.errorBody.code == "invalid_input")
        #expect(dry.exitCode == 4)
        #expect(dry.errorBody.message == real.errorBody.message)
        #expect(dry.errorBody.fix == real.errorBody.fix)
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).isEmpty)

        let longest = target(length: Int(PATH_MAX) - 1)
        #expect(try export(fixture, ["--output", longest.path, "--dry-run"]).0.outputPath == longest.path)
        #expect(try export(fixture, ["--output", longest.path]).0.written)
        #expect(try Data(contentsOf: longest) == exportedBytes)
    }

    @Test("export refuses an output that ends in a slash, dry run or not, instead of writing a file named as the folder")
    func exportRefusesAnOutputEndingInASlash() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let folder = fixture.root.appendingPathComponent("not-yet", isDirectory: true)
        let typed = folder.path + "/"

        for arguments in [["--output", typed], ["--output", typed, "--dry-run"]] {
            let error = try #require(cliError { _ = try export(fixture, arguments) }, "\(arguments)")
            #expect(error.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error.exitCode == 4, "\(arguments)")
            #expect(error.errorBody.message == "\(folder.path)/ names a folder, and export writes a file.", "\(arguments)")
            #expect(error.errorBody.fix == "Pass --output with a file path, such as \(folder.appendingPathComponent("dictionary.json").path), in a folder that exists.", "\(arguments)")
        }
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        #expect(try fixture.folderFiles() == ["config.json"])
    }

    @Test("add of a word the built-in default already holds names the word to edit, because the default's id lasts one run")
    func addOverTheDefaultNamesTheWord() throws {
        let fixture = try DictionaryCLIFixture()
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()

        let error = try #require(cliError { _ = try add(fixture, probe, ["Muesli"]) })

        #expect(error.errorBody.code == "invalid_input")
        #expect(error.exitCode == 4)
        let fix = try #require(error.errorBody.fix)
        #expect(fix.range(of: "[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}", options: .regularExpression) == nil, "\(fix)")
        #expect(fix == "Use `muesli-cli dictionary edit 'muesli'` to change it.")
        #expect(try fixture.configFiles() == ["config.json"])

        let tricky = try DictionaryCLIFixture(words: [CustomWord(id: id(7), word: "O'Brien", replacement: nil)])
        defer { tricky.remove() }
        let stored = try #require(cliError { _ = try add(tricky, probe, ["o'brien"]) })
        #expect(stored.errorBody.fix == "Use `muesli-cli dictionary edit \(id(7).uuidString)` to change it.")
    }

    @Test("edit refuses a blank --add-tag as it refuses a blank --remove-tag, and writes nothing")
    func editRefusesABlankAddTag() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let before = try fixture.configBytes()

        for tag in ["", "   "] {
            let error = cliError { _ = try edit(fixture, probe, ["zebra", "--add-tag", tag]) }
            #expect(error?.errorBody.code == "invalid_input", "\"\(tag)\"")
            #expect(error?.exitCode == 4, "\"\(tag)\"")
            #expect(error?.errorBody.message == "A tag cannot be blank.", "\"\(tag)\"")
        }
        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])
        #expect(probe.notices == 0)
    }

    @Test("a remove that a running Muesli saves over twice fails with config_overwritten and exit 8")
    func removeOverwrittenTwiceFailsLoudly() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let original = try fixture.configBytes()
        let probe = DictionaryWriteProbe()
        probe.running = true
        probe.duringWait = { _ in try? original.write(to: fixture.configURL) }

        let error = try #require(cliError { _ = try remove(fixture, probe, ["zebra"]) })

        #expect(error.errorBody.code == "config_overwritten")
        #expect(error.exitCode == 8)
        #expect(error.errorBody.fix == "Close Muesli, then run the command again.")
        #expect(probe.waits == [1.5, 1.5])
        #expect(probe.notices == 2)
        #expect(try stored(fixture).map(\.id) == [id(1), id(2), id(3)])
    }

    @Test("the live write environment posts the notice the app's relay listens for")
    @MainActor
    func liveEnvironmentPostsTheRelayNotice() async throws {
        var seen = 0
        let observer = DistributedNotificationCenter.default().addObserver(
            forName: DictionaryChanges.crossProcessDidChange, object: nil, queue: .main
        ) { _ in seen += 1 }
        defer { DistributedNotificationCenter.default().removeObserver(observer) }

        DictionaryWriteEnvironment.live.postNotice()

        let deadline = Date().addingTimeInterval(10)
        while seen == 0, Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        #expect(seen >= 1)
    }

    @Test("the write commands are registered under muesli-cli dictionary")
    func writeCommandsAreRegistered() throws {
        #expect(try MuesliCLI.parseAsRoot(["dictionary", "add", "Nova", "--dry-run"]) is DictionaryAddCommand)
        #expect(try MuesliCLI.parseAsRoot(["dictionary", "edit", "Nova", "--threshold", "90"]) is DictionaryEditCommand)
        #expect(try MuesliCLI.parseAsRoot(["dictionary", "remove", "Nova"]) is DictionaryRemoveCommand)
        #expect(try MuesliCLI.parseAsRoot(["dictionary", "import", "words.json"]) is DictionaryImportCommand)
        #expect(try MuesliCLI.parseAsRoot(["dictionary", "export"]) is DictionaryExportCommand)
    }
}
