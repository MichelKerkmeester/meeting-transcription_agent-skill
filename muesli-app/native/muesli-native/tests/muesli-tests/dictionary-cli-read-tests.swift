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

    /// Every file of the folder, so a read that leaves any file behind, not only a config one, shows up.
    func folderFiles() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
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

    /// Runs `body` and checks that config.json holds the same bytes afterwards, or is still
    /// absent, and that the folder gained or lost no file, because a read command never saves
    /// the config, backs it up or leaves a temporary file beside it.
    private func expectFolderUnchanged(
        _ fixture: DictionaryCLIFixture,
        _ label: String,
        sourceLocation: SourceLocation = #_sourceLocation,
        _ body: () throws -> Void
    ) throws {
        let bytes = try? fixture.configBytes()
        let files = try fixture.folderFiles()
        try body()
        #expect((try? fixture.configBytes()) == bytes, "\(label): config.json changed", sourceLocation: sourceLocation)
        #expect(try fixture.folderFiles() == files, "\(label): the folder's files changed", sourceLocation: sourceLocation)
    }

    @Test("list, show, export without --output and apply --text leave config.json byte for byte as it was and add no file, whatever the dictionary holds")
    func readsWriteNothing() throws {
        let fixtures: [(name: String, fixture: DictionaryCLIFixture, state: String, shows: String)] = [
            ("stored", try DictionaryCLIFixture(words: words), "stored", "Caivex"),
            ("empty", try DictionaryCLIFixture(rawWords: "[]"), "stored", "muesli"),
            ("absent key", try DictionaryCLIFixture(), "absentKey", "muesli"),
            ("undecodable", try DictionaryCLIFixture(rawWords: "\"not a list of words\""), "undecodable", "muesli"),
        ]
        defer { fixtures.forEach { $0.fixture.remove() } }

        for (name, fixture, state, shows) in fixtures {
            let location = fixture.location
            try expectFolderUnchanged(fixture, name) {
                let (listed, _) = try DictionaryListCommand.parse(["--sort", "az"] + location).output()
                #expect(listed.dictionaryState == state, "\(name)")
                // The empty dictionary holds no word to show, and its refusal must write nothing either.
                if name == "empty" {
                    #expect(cliError { _ = try DictionaryShowCommand.parse([shows] + location).output() }?.exitCode == 3, "\(name)")
                } else {
                    #expect(try DictionaryShowCommand.parse([shows] + location).output().0.word.word == shows, "\(name)")
                }
                #expect(try DictionaryExportCommand.parse(location).output().0.count == listed.total, "\(name)")
                _ = try DictionaryApplyCommand.parse(["--text", "we met caivex over muesli"] + location).output()
            }
        }
    }

    /// The meeting asked for is not the first one stored, so a command that reads any other
    /// meeting, or the first, gives a different text than the one checked here.
    @Test("apply --meeting runs the dictionary over that meeting's stored transcript and changes neither the meeting nor the folder")
    func applyMeetingReadsThatMeeting() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let decoy = try fixture.meeting(transcript: "[10:00:01] Speaker 1: a zebra and nothing else", notes: "Synthetic notes about caivex")
        let transcript = "[10:00:05] Speaker 1: we met at the plinth arkade\n[10:00:09] Ada Synthetic: nothing here\n[10:01:00] Speaker 2: bring an éclair"
        let meetingID = try fixture.meeting(transcript: transcript, notes: "Synthetic notes about plinth arkade")
        #expect(meetingID != decoy)
        let rowBefore = try fixture.meetingRow(meetingID)
        let decoyBefore = try fixture.meetingRow(decoy)

        var payload: DictionaryApplyPayload?
        try expectFolderUnchanged(fixture, "apply --meeting") {
            payload = try DictionaryApplyCommand.parse(["--meeting", "\(meetingID)"] + fixture.location).output().0
        }
        let applied = try #require(payload)

        #expect(applied.source == "meeting")
        #expect(applied.meetingID == meetingID)
        #expect(applied.text == "[10:00:05] Speaker 1: we met at the Plinth Arcade\n[10:00:09] Ada Synthetic: nothing here\n[10:01:00] Speaker 2: bring an Eclair")
        #expect(applied.lineCount == 3)
        #expect(applied.changedLineCount == 2)
        #expect(applied.replacements.map(\.line) == [1, 3])
        #expect(applied.replacements.map(\.heard) == ["plinth arkade", "éclair"])
        #expect(applied.replacements.map(\.entryID) == [id(4).uuidString, id(3).uuidString])
        #expect(applied.replacements.map(\.written) == ["Plinth Arcade", "Eclair"])
        #expect(try fixture.meetingRow(meetingID) == rowBefore)
        #expect(try fixture.meetingRow(decoy) == decoyBefore)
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

    /// An empty stored list is the operator's choice, not a missing key, so it must list nothing
    /// instead of the built-in default.
    @Test("an empty stored dictionary lists no words, counts 0 and prints the success envelope")
    func listEmptyDictionary() throws {
        let fixture = try DictionaryCLIFixture(rawWords: "[]")
        defer { fixture.remove() }

        for arguments in [[], ["--sort", "az", "--limit", "5"]] {
            let (payload, warnings) = try list(fixture, arguments)
            #expect(payload.words.isEmpty, "\(arguments)")
            #expect(payload.shown == 0, "\(arguments)")
            #expect(payload.total == 0, "\(arguments)")
            #expect(payload.countLabel == "0 words", "\(arguments)")
            #expect(payload.tagCounts.isEmpty, "\(arguments)")
            #expect(payload.dictionaryState == "stored", "\(arguments)")
            #expect(!payload.usesBuiltInDefault, "\(arguments)")
            #expect(warnings.isEmpty, "\(arguments)")

            // The envelope as `run()` prints it, with the clock and the store path left blank.
            let envelope = try DictionaryCLIFixture.json(SuccessEnvelope(
                command: "muesli-cli dictionary list",
                data: payload,
                meta: MetaBody(schemaVersion: 1, generatedAt: "", dbPath: "", warnings: warnings)
            ))
            #expect(envelope == """
            {"command":"muesli-cli dictionary list","data":{"countLabel":"0 words","dictionaryState":"stored",\
            "shown":0,"tagCounts":[],"total":0,"usesBuiltInDefault":false,"words":[]},\
            "meta":{"dbPath":"","generatedAt":"","schemaVersion":1,"warnings":[]},"ok":true}
            """, "\(arguments)")
        }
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
            #expect(payload.countLabel == "1 word")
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
        // An id with hex letters, so its lowercased and uppercased forms really differ.
        let hexID = UUID(uuidString: "00000000-0000-0000-0000-00000000000A")!
        let fixture = try DictionaryCLIFixture(words: words + [CustomWord(id: hexID, word: "Vellumkin", replacement: nil)])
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
        #expect(try show(fixture, hexID.uuidString.lowercased()).0.word.word == "Vellumkin")
        #expect(try show(fixture, hexID.uuidString.uppercased()).0.word.word == "Vellumkin")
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
            // A query searches text, never ids, so the fix names the plain list for the ids too.
            #expect(error.errorBody.fix == "Run `muesli-cli dictionary list` to see every word with its id, or `muesli-cli dictionary list --query <text>` to find a word by its text.")
        }
        let blank = cliError { _ = try show(fixture, "   ") }
        #expect(blank?.exitCode == 4)
    }

    /// The words of an undecodable config are the built-in default, so a word the operator stored
    /// is missing there because the file cannot be read, not because it was never added.
    @Test("show on a dictionary that does not decode refuses a word the default lacks as the writes do, and still shows a default word")
    func showOnAnUndecodableDictionary() throws {
        let broken = try DictionaryCLIFixture(rawWords: "\"not a list of words\"")
        defer { broken.remove() }
        let refusal = DictionaryCLI.cliError(.storedDictionaryUndecodable)

        for target in ["Quellmark", id(99).uuidString] {
            let error = try #require(cliError { _ = try show(broken, target) }, "\(target)")
            #expect(error.errorBody.code == "invalid_input", "\(target)")
            #expect(error.exitCode == 4, "\(target)")
            #expect(error.errorBody.message == refusal.errorBody.message, "\(target)")
            #expect(error.errorBody.fix == refusal.errorBody.fix, "\(target)")
        }
        let blank = try #require(cliError { _ = try show(broken, "   ") })
        #expect(blank.errorBody.message == "No word or id was given.")

        let (shown, warnings) = try show(broken, "MUESLI")
        #expect(shown.word.word == "muesli")
        #expect(shown.dictionaryState == "undecodable")
        #expect(warnings.contains { $0.contains("cannot be read") })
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

    /// A config that cannot be used is where a command is most tempted to say what it found, so
    /// every read command's output, warning, error message and fix is checked against configs
    /// that are not JSON, not an object, unreadable, missing or holding a dictionary that does not
    /// decode, each with the sentinel keys and an API-key-shaped value beside it.
    @Test("no read command's error, fix or warning quotes a config value when config.json cannot be used")
    func errorPathsHoldNoConfigValue() throws {
        let apiKey = "sk-ant-api03-SENTINEL-APIKEY-0004"
        let extraKey = "openai_api_key"
        let undecodableWord = "SENTINEL-WORD-0005"
        let secrets = DictionaryCLIFixture.sentinels + DictionaryCLIFixture.otherKeys + [apiKey, extraKey, undecodableWord]
        let members = zip(DictionaryCLIFixture.otherKeys + [extraKey], DictionaryCLIFixture.sentinels + [apiKey])
            .map { "\"\($0)\" : \"\($1)\"" }
            .joined(separator: ",\n  ")

        // Each config's text, or nil for no file, the mode to give the file, and the error code
        // every command that reads it must refuse with, or nil when it reads.
        let configs: [(name: String, text: String?, mode: Int?, refusal: String?)] = [
            ("not JSON", "{\n  \(members),\n  \"custom_words\" : [ \"\(undecodableWord)\" ", nil, "invalid_input"),
            ("not an object", "[ {\n  \(members)\n} ]\n", nil, "invalid_input"),
            ("unreadable", "{\n  \(members),\n  \"custom_words\" : []\n}\n", 0o000, "invalid_input"),
            ("missing", nil, nil, "not_found"),
            ("undecodable dictionary", "{\n  \(members),\n  \"custom_words\" : [ { \"word\" : \"\(undecodableWord)\", \"replacement\" : 7 } ]\n}\n", nil, nil),
        ]

        for config in configs {
            let fixture = try DictionaryCLIFixture(writeConfig: false)
            defer {
                try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fixture.configURL.path)
                fixture.remove()
            }
            if let text = config.text {
                try Data(text.utf8).write(to: fixture.configURL)
            }
            if let mode = config.mode {
                try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: fixture.configURL.path)
            }
            let existing = fixture.root.appendingPathComponent("existing-export.json")
            try Data("[]".utf8).write(to: existing)
            let newExport = fixture.root.appendingPathComponent("new-export.json").path
            let location = fixture.location

            func encoded<Payload: Encodable>(_ result: (Payload, [String])) throws -> [String] {
                [try DictionaryCLIFixture.json(result.0)] + result.1
            }
            let runs: [(command: String, readsConfig: Bool, run: () throws -> [String])] = [
                ("list", true, { try encoded(DictionaryListCommand.parse(location).output()) }),
                ("list", true, { try encoded(DictionaryListCommand.parse(["--tag", "nosuchtag"] + location).output()) }),
                ("show", true, { try encoded(DictionaryShowCommand.parse(["muesli"] + location).output()) }),
                ("show", true, { try encoded(DictionaryShowCommand.parse(["Quellmark"] + location).output()) }),
                ("export", true, { try encoded(DictionaryExportCommand.parse(location).output()) }),
                ("export", true, { try encoded(DictionaryExportCommand.parse(["--output", newExport, "--dry-run"] + location).output()) }),
                ("export", true, { try encoded(DictionaryExportCommand.parse(["--output", existing.path, "--dry-run"] + location).output()) }),
                ("apply", true, { try encoded(DictionaryApplyCommand.parse(["--text", "we met muesli"] + location).output()) }),
                ("apply", true, { try encoded(DictionaryApplyCommand.parse(["--stdin"] + location).output(standardInput: { Data([0xFF, 0xFE]) })) }),
                ("apply", true, { try encoded(DictionaryApplyCommand.parse(["--meeting", "999"] + location).output()) }),
                ("apply", false, { try encoded(DictionaryApplyCommand.parse(["--text", "x", "--stdin"] + location).output()) }),
            ]

            var outputs: [String] = []
            var refusals = 0
            try expectFolderUnchanged(fixture, config.name) {
                for attempt in runs {
                    let label = "\(config.name): \(attempt.command)"
                    do {
                        outputs += try attempt.run()
                    } catch let error as CLIError {
                        if attempt.readsConfig, let refusal = config.refusal {
                            #expect(error.errorBody.code == refusal, "\(label)")
                            refusals += 1
                        }
                        outputs.append(try DictionaryCLIFixture.failureJSON(error, command: "muesli-cli dictionary \(attempt.command)"))
                        outputs.append(error.errorBody.message)
                        if let fix = error.errorBody.fix { outputs.append(fix) }
                    } catch {
                        Issue.record("\(label): expected a CLIError, got \(error)")
                    }
                }
            }
            // The unreadable file reads as nil before and after, so its bytes are compared once
            // it can be read again.
            if let text = config.text {
                try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fixture.configURL.path)
                #expect(try fixture.configBytes() == Data(text.utf8), "\(config.name)")
            }

            // Every config-reading run of a broken config refused, so the check covers each
            // command's error path instead of passing on an output that never appeared.
            if config.refusal != nil {
                #expect(refusals == runs.filter(\.readsConfig).count, "\(config.name)")
            }
            #expect(!FileManager.default.fileExists(atPath: newExport), "\(config.name)")
            #expect(outputs.count >= runs.count, "\(config.name)")
            for output in outputs {
                for secret in secrets {
                    #expect(!output.contains(secret), "\(config.name): \(secret) in \(output)")
                }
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
