// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary CLI Read Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore
import Testing
@testable import MuesliCLI

/// A synthetic support folder for the dictionary command suites: a config.json with invented
/// words and sentinel values in other keys, and a meeting store when a test needs one. Nothing
/// here reads the operator's settings or library.
struct DictionaryCLIFixture {
    /// Values of keys other than the dictionary. No command output may hold one of them.
    static let sentinels = ["SENTINEL-ANTHROPIC-0001", "SENTINEL-URL-0002", "SENTINEL-USER-0003"]
    static let otherKeys = ["anthropic_api_key", "custom_llm_url", "user_name"]

    let root: URL

    var configURL: URL { root.appendingPathComponent("config.json") }
    var databaseURL: URL { root.appendingPathComponent("muesli.db") }
    var context: CLIContext { CLIContext(dbPath: nil, supportDir: root.path) }
    var location: [String] { ["--support-dir", root.path] }

    /// A config.json holding `words`, or the raw text `rawWords` as the dictionary value, or no
    /// dictionary key when both are nil. `writeConfig: false` leaves the folder without the file.
    init(words: [CustomWord]? = nil, rawWords: String? = nil, writeConfig: Bool = true) throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-dictionary-cli-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        guard writeConfig else { return }
        var members = zip(Self.otherKeys, Self.sentinels).map { "\"\($0)\" : \"\($1)\"" }
        if let rawWords {
            members.append("\"custom_words\" : \(rawWords)")
        } else if let words {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            members.append("\"custom_words\" : \(String(decoding: try encoder.encode(words), as: UTF8.self))")
        }
        try Data(("{\n  " + members.joined(separator: ",\n  ") + "\n}\n").utf8).write(to: configURL)
    }

    func remove() { try? FileManager.default.removeItem(at: root) }

    func configBytes() throws -> Data { try Data(contentsOf: configURL) }

    /// The files of the folder that belong to the config, so a backup or a temporary file shows up.
    func configFiles() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: root.path).filter { $0.contains("config") }.sorted()
    }

    func meeting(transcript: String, notes: String = "") throws -> Int64 {
        let store = DictationStore(databaseURL: databaseURL)
        try store.migrateIfNeeded()
        let start = Date(timeIntervalSince1970: 1_775_000_000)
        return try store.insertMeeting(
            title: "Synthetic meeting",
            calendarEventID: nil,
            startTime: start,
            endTime: start.addingTimeInterval(120),
            rawTranscript: transcript,
            formattedNotes: notes,
            micAudioPath: nil,
            systemAudioPath: nil
        )
    }

    /// The stored meeting row as JSON, so a test can tell it is byte for byte the same afterwards.
    func meetingRow(_ id: Int64) throws -> Data {
        let record = try #require(try DictationStore(databaseURL: databaseURL).meeting(id: id))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(record)
    }

    static func json<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }

    /// The failure envelope the command prints for an error, as the main entry point prints it.
    static func failureJSON(_ error: CLIError, command: String) throws -> String {
        try json(FailureEnvelope(
            command: command,
            error: error.errorBody,
            meta: MetaBody(schemaVersion: 1, generatedAt: "", dbPath: "", warnings: [])
        ))
    }
}

@Suite("Dictionary CLI read", .serialized)
struct DictionaryCLIReadTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    private func id(_ n: Int) -> UUID {
        UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
    }

    /// The same shape as the Dictionary screen's own tests: undated and dated words, a plain
    /// word, an empty replacement, the three threshold bands and two spellings of one tag.
    private var words: [CustomWord] {
        [
            CustomWord(id: id(1), word: "zebra", replacement: nil),
            CustomWord(id: id(2), word: "Caivex", replacement: "Caivex", matchingThreshold: 0.92, tags: ["Client"]),
            CustomWord(id: id(3), word: "éclair", replacement: "Eclair", matchingThreshold: 0.70, addedAt: t0.addingTimeInterval(100), tags: ["Food"]),
            CustomWord(id: id(4), word: "plinth arcade", replacement: "Plinth Arcade", addedAt: t0, tags: ["client"]),
            CustomWord(id: id(5), word: "Zentrabox", replacement: "", addedAt: t0.addingTimeInterval(100)),
        ]
    }

    private func list(_ fixture: DictionaryCLIFixture, _ arguments: [String]) throws -> (DictionaryListPayload, [String]) {
        try DictionaryListCommand.parse(arguments + fixture.location).output()
    }

    private func show(_ fixture: DictionaryCLIFixture, _ target: String) throws -> (DictionaryShowPayload, [String]) {
        try DictionaryShowCommand.parse([target] + fixture.location).output()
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

    @Test("list maps every filter and sort flag onto the Dictionary screen's query and gives its words in its order")
    func listFollowsTheScreenRules() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }

        func query(_ change: (inout DictionaryQuery) -> Void) -> DictionaryQuery {
            var query = DictionaryQuery()
            change(&query)
            return query
        }
        let cases: [(arguments: [String], expected: [String], query: DictionaryQuery)] = [
            ([], ["Zentrabox", "éclair", "plinth arcade", "Caivex", "zebra"], query { _ in }),
            (["--sort", "newest"], ["Zentrabox", "éclair", "plinth arcade", "Caivex", "zebra"], query { $0.sort = .newest }),
            (["--sort", "oldest"], ["zebra", "Caivex", "plinth arcade", "éclair", "Zentrabox"], query { $0.sort = .oldest }),
            (["--sort", "az"], ["Caivex", "éclair", "plinth arcade", "zebra", "Zentrabox"], query { $0.sort = .alphabetical }),
            (["--sort", "za"], ["Zentrabox", "zebra", "plinth arcade", "éclair", "Caivex"], query { $0.sort = .reverseAlphabetical }),
            (["--replacement", "with", "--sort", "oldest"], ["Caivex", "plinth arcade", "éclair"], query { $0.replacement = .withReplacement; $0.sort = .oldest }),
            (["--replacement", "plain", "--sort", "oldest"], ["zebra", "Zentrabox"], query { $0.replacement = .plain; $0.sort = .oldest }),
            (["--threshold", "strict"], ["Caivex"], query { $0.threshold = .strict }),
            (["--threshold", "standard", "--sort", "oldest"], ["zebra", "plinth arcade", "Zentrabox"], query { $0.threshold = .standard; $0.sort = .oldest }),
            (["--threshold", "loose"], ["éclair"], query { $0.threshold = .loose }),
            (["--tag", "CLIENT", "--sort", "oldest"], ["Caivex", "plinth arcade"], query { $0.tag = .tag("CLIENT"); $0.sort = .oldest }),
            (["--untagged", "--sort", "oldest"], ["zebra", "Zentrabox"], query { $0.tag = .untagged; $0.sort = .oldest }),
            (["--query", "ECLAIR"], ["éclair"], query { $0.search = "ECLAIR" }),
            (["--query", "arcade"], ["plinth arcade"], query { $0.search = "arcade" }),
            (["--query", "zen", "--replacement", "plain"], ["Zentrabox"], query { $0.search = "zen"; $0.replacement = .plain }),
        ]
        for testCase in cases {
            let (payload, warnings) = try list(fixture, testCase.arguments)
            #expect(payload.words.map(\.word) == testCase.expected, "\(testCase.arguments)")
            #expect(payload.words.map(\.id) == DictionaryBrowser.visible(words, query: testCase.query).map(\.id.uuidString), "\(testCase.arguments)")
            #expect(warnings.isEmpty, "\(testCase.arguments)")
        }

        // The screen drops a tag filter no word carries, so the command does too, and says so.
        let (unknownTag, warnings) = try list(fixture, ["--tag", "nosuchtag", "--sort", "oldest"])
        #expect(unknownTag.words.map(\.word) == ["zebra", "Caivex", "plinth arcade", "éclair", "Zentrabox"])
        #expect(warnings.contains { $0.contains("nosuchtag") })
    }

    @Test("list gives the shown and total counts, the screen's count label and the tag counts of every word")
    func listCountsAndTagCounts() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }

        // The shown words carry no tag, so tag counts taken from them instead of from every word would be empty.
        let (filtered, _) = try list(fixture, ["--replacement", "plain", "--sort", "oldest", "--limit", "1"])
        #expect(filtered.words.map(\.word) == ["zebra"])
        #expect(filtered.shown == 2)
        #expect(filtered.total == 5)
        #expect(filtered.countLabel == "2 of 5 words")
        #expect(filtered.tagCounts.map(\.tag) == ["Client", "Food"])
        #expect(filtered.tagCounts.map(\.count) == [2, 1])
        #expect(filtered.dictionaryState == "stored")
        #expect(!filtered.usesBuiltInDefault)

        let (all, _) = try list(fixture, [])
        #expect(all.words.count == 5)
        #expect(all.shown == 5)
        #expect(all.countLabel == "5 words")
    }

    @Test("a config without the key, or with one that does not decode, lists the built-in default and flags it")
    func listFlagsTheBuiltInDefault() throws {
        let absent = try DictionaryCLIFixture()
        let broken = try DictionaryCLIFixture(rawWords: "\"not a list of words\"")
        defer { absent.remove(); broken.remove() }

        for (fixture, state) in [(absent, "absentKey"), (broken, "undecodable")] {
            let (payload, warnings) = try list(fixture, [])
            #expect(payload.words.map(\.word) == DictionaryConfigFile.builtInDefaultWords.map(\.word))
            #expect(payload.words.map(\.replacement) == DictionaryConfigFile.builtInDefaultWords.map(\.replacement))
            #expect(payload.usesBuiltInDefault)
            #expect(payload.dictionaryState == state)
            #expect(warnings.contains { $0.contains("built-in default") })

            let (shown, showWarnings) = try show(fixture, "muesli")
            #expect(shown.word.word == "muesli")
            #expect(shown.usesBuiltInDefault)
            #expect(!showWarnings.isEmpty)
        }
    }

    @Test("list refuses a flag value outside its choices with invalid_input and exit 4")
    func listRefusesBadFlags() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let bad: [[String]] = [
            ["--sort", "sideways"],
            ["--replacement", "maybe"],
            ["--threshold", "tight"],
            ["--tag", "client", "--untagged"],
            ["--limit", "0"],
        ]
        for arguments in bad {
            let error = cliError { _ = try list(fixture, arguments) }
            #expect(error?.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error?.exitCode == 4, "\(arguments)")
        }
    }

    @Test("show finds one word by id or by its text and prints every field of it")
    func showByIDOrText() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let expected = DictionaryWordRow(
            id: id(3).uuidString,
            word: "éclair",
            replacement: "Eclair",
            thresholdPercent: 70,
            tags: ["Food"],
            addedAt: CustomWord.addedAtString(from: t0.addingTimeInterval(100))
        )

        #expect(try show(fixture, id(3).uuidString).0.word == expected)
        #expect(try show(fixture, id(3).uuidString.lowercased()).0.word == expected)
        #expect(try show(fixture, "  ÉCLAIR ").0.word == expected)
        #expect(try show(fixture, "plinth    arcade").0.word.id == id(4).uuidString)
        #expect(try show(fixture, "Caivex").0.word.thresholdPercent == 92)
        #expect(try show(fixture, "zebra").0.word.addedAt == nil)
        let text = try DictionaryCLIFixture.json(try show(fixture, "éclair").0)
        #expect(text.contains("\"thresholdPercent\":70"))
        #expect(text.contains("\"dictionaryState\":\"stored\""))
    }

    @Test("show names an unknown id or word with not_found and exit 3 in the failure envelope")
    func showUnknownIsNotFound() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }

        for target in [id(99).uuidString, "Quellmark"] {
            let error = try #require(cliError { _ = try show(fixture, target) })
            #expect(error.errorBody.code == "not_found")
            #expect(error.exitCode == 3)
            let envelope = try DictionaryCLIFixture.failureJSON(error, command: "muesli-cli dictionary show")
            #expect(envelope.contains("\"ok\":false"))
            #expect(envelope.contains("\"code\":\"not_found\""))
        }
        let blank = cliError { _ = try show(fixture, "   ") }
        #expect(blank?.exitCode == 4)
    }

    @Test("a text two stored words share is refused with both ids, and each id still finds its word")
    func showSharedTextNamesBothIDs() throws {
        let twins = words + [
            CustomWord(id: id(7), word: "Quellmark", replacement: nil),
            CustomWord(id: id(8), word: "quellmark", replacement: "Quellmark"),
        ]
        let fixture = try DictionaryCLIFixture(words: twins)
        defer { fixture.remove() }

        let error = try #require(cliError { _ = try show(fixture, "QUELLMARK") })
        #expect(error.errorBody.code == "invalid_input")
        #expect(error.exitCode == 4)
        #expect(error.errorBody.message.contains(id(7).uuidString))
        #expect(error.errorBody.message.contains(id(8).uuidString))
        #expect(try show(fixture, id(8).uuidString).0.word.word == "quellmark")
    }

    @Test("a support folder without config.json is not_found with exit 3, and no error quotes a word")
    func missingConfigIsNotFoundWithoutWords() throws {
        let missing = try DictionaryCLIFixture(writeConfig: false)
        let garbled = try DictionaryCLIFixture(writeConfig: false)
        defer { missing.remove(); garbled.remove() }
        try Data("{ \"custom_words\" : [ \"Zentrabox\", \"Quellmark\" ".utf8).write(to: garbled.configURL)

        let attempts: [(String, () throws -> Void)] = [
            ("list", { _ = try self.list(missing, ["--query", "Zentrabox"]) }),
            ("show", { _ = try self.show(missing, "Zentrabox") }),
            ("apply", { _ = try DictionaryApplyCommand.parse(["--text", "Zentrabox"] + missing.location).output() }),
        ]
        for (name, attempt) in attempts {
            let error = try #require(cliError(attempt), "\(name)")
            #expect(error.errorBody.code == "not_found", "\(name)")
            #expect(error.exitCode == 3, "\(name)")
            #expect(error.errorBody.message.contains("config.json"), "\(name)")
            #expect(error.errorBody.fix?.contains("--support-dir") == true, "\(name)")
            let envelope = try DictionaryCLIFixture.failureJSON(error, command: "muesli-cli dictionary \(name)")
            #expect(!envelope.contains("Zentrabox"), "\(name)")
        }

        let unreadable = try #require(cliError { _ = try self.show(garbled, "Zentrabox") })
        #expect(unreadable.exitCode == 4)
        let envelope = try DictionaryCLIFixture.failureJSON(unreadable, command: "muesli-cli dictionary show")
        #expect(!envelope.contains("Zentrabox"))
        #expect(!envelope.contains("Quellmark"))
    }

    @Test("no read command prints another config key or its value")
    func outputsHoldNoOtherKey() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }

        var outputs: [String] = []
        let (listed, listWarnings) = try list(fixture, ["--tag", "nosuchtag"])
        outputs += [try DictionaryCLIFixture.json(listed)] + listWarnings
        let (shown, showWarnings) = try show(fixture, "Caivex")
        outputs += [try DictionaryCLIFixture.json(shown)] + showWarnings
        let (applied, applyWarnings) = try DictionaryApplyCommand.parse(["--text", "we met caivex"] + fixture.location).output()
        outputs += [try DictionaryCLIFixture.json(applied)] + applyWarnings
        if let error = cliError({ _ = try self.show(fixture, "Quellmark") }) {
            outputs.append(try DictionaryCLIFixture.failureJSON(error, command: "muesli-cli dictionary show"))
        }

        #expect(outputs.count >= 4)
        for output in outputs {
            for secret in DictionaryCLIFixture.sentinels + DictionaryCLIFixture.otherKeys {
                #expect(!output.contains(secret), "\(secret)")
            }
        }
    }

    @Test("the dictionary group is registered under muesli-cli with list, show and apply")
    func commandsAreRegistered() throws {
        #expect(try MuesliCLI.parseAsRoot(["dictionary", "list", "--sort", "az"]) is DictionaryListCommand)
        #expect(try MuesliCLI.parseAsRoot(["dictionary", "show", "Zentrabox"]) is DictionaryShowCommand)
        #expect(try MuesliCLI.parseAsRoot(["dictionary", "apply", "--text", "zentrabox"]) is DictionaryApplyCommand)
    }

    @Test("muesli-cli spec lists the eight dictionary commands, each with its usage and an example, and every write names --dry-run")
    func specListsTheDictionaryCommands() {
        let names = ["list", "show", "add", "edit", "remove", "import", "export", "apply"].map { "dictionary \($0)" }
        let entries = MuesliCLI.specPayload().commands.filter { $0.name.hasPrefix("dictionary ") }
        #expect(entries.map(\.name) == names)
        for entry in entries {
            #expect(entry.usage.hasPrefix("muesli-cli \(entry.name)"), "\(entry.name)")
            #expect(!entry.summary.isEmpty, "\(entry.name)")
            #expect(!entry.examples.isEmpty, "\(entry.name)")
            #expect(entry.examples.allSatisfy { $0.hasPrefix("muesli-cli \(entry.name)") }, "\(entry.name)")
        }
        for name in ["add", "edit", "remove", "import", "export"] {
            #expect(entries.first { $0.name == "dictionary \(name)" }?.usage.contains("--dry-run") == true, "\(name)")
        }
    }
}
