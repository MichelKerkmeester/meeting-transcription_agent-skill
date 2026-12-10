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

        let cases: [[String]] = [
            ["  "], ["ZEBRA"], ["Plinth   Arcade"], ["Nova", "nova"],
            ["Nova", "--threshold", "69"], ["Nova", "--threshold", "96"], ["Nova", "--tag", " "],
        ]
        for arguments in cases {
            let error = cliError { _ = try add(fixture, probe, arguments) }
            #expect(error?.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error?.exitCode == 4, "\(arguments)")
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

        let cases: [[String]] = [
            ["zebra", "Caivex", "--rename", "Okapi"],
            ["zebra", "--rename", "CAIVEX"],
            ["zebra", "--rename", "  "],
            ["zebra"],
            ["zebra", "--replacement", "Zebra", "--clear-replacement"],
            ["zebra", "--threshold", "96"],
        ]
        for arguments in cases {
            let error = cliError { _ = try edit(fixture, probe, arguments) }
            #expect(error?.errorBody.code == "invalid_input", "\(arguments)")
            #expect(error?.exitCode == 4, "\(arguments)")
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
          {"word": "Loosely", "matching_threshold": 0.5}
        ]
        """
        let file = try writeFile(fixture, "portable.json", portable)
        let decoded = try CustomWordDictionaryCodec.decodeReportingAdjustments(Data(portable.utf8))
        let expected = CustomWordDictionaryCodec.merge(decoded.words, into: try stored(fixture), now: probe.now)

        let (payload, _) = try importing(fixture, probe, [file.path])
        let summary = try #require(payload.importSummary)
        #expect(summary.addedCount == expected.addedCount)
        #expect(summary.updatedCount == expected.updatedCount)
        #expect(summary.skippedCount == expected.skippedCount)
        #expect(summary.adjustedThresholdCount == 1)
        let counts: [Int] = [summary.addedCount, summary.updatedCount, summary.skippedCount]
        #expect(counts == [2, 1, 2])
        let after = try stored(fixture)
        #expect(after.map(\.word) == expected.words.map(\.word))
        #expect(after.map(\.replacement) == expected.words.map(\.replacement))
        #expect(after.map(\.matchingThreshold) == expected.words.map(\.matchingThreshold))
        #expect(after.map(\.addedAt) == expected.words.map(\.addedAt))
        #expect(after.prefix(3).map(\.id) == [id(1), id(2), id(3)])
        #expect(after.first { $0.word == "Loosely" }?.matchingThreshold == 0.70)

        let config = try writeFile(fixture, "other-config.json", #"{"user_name": "someone", "custom_words": [{"id": "00000000-0000-0000-0000-000000000099", "word": "Okapi", "matching_threshold": 0.8}]}"#)
        let (fromConfig, _) = try importing(fixture, probe, [config.path])
        #expect(fromConfig.importSummary?.addedCount == 1)
        #expect(try stored(fixture).last?.word == "Okapi")
        #expect(try stored(fixture).last?.id != id(99))

        let current = try fixture.configBytes()
        let missing = cliError { _ = try importing(fixture, probe, [fixture.root.appendingPathComponent("absent.json").path]) }
        #expect(missing?.errorBody.code == "not_found")
        #expect(missing?.exitCode == 3)
        let garbage = try writeFile(fixture, "garbage.json", "not json")
        let invalid = cliError { _ = try importing(fixture, probe, [garbage.path]) }
        #expect(invalid?.errorBody.code == "invalid_input")
        #expect(invalid?.exitCode == 4)
        #expect(try fixture.configBytes() == current)
    }

    @Test("export returns the screen's portable array, writes its exact bytes to a new file and never overwrites one")
    func exportWords() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let before = try fixture.configBytes()
        let current = try DictionaryConfigFile.read(fixture.configURL).words

        let (inline, _) = try export(fixture, [])
        #expect(inline.count == 3)
        #expect(inline.outputPath == nil)
        let rows = try #require(inline.words)
        #expect(rows.map(\.word) == ["zebra", "Caivex", "plinth arcade"])
        #expect(rows[1].matchingThreshold == 0.92)
        #expect(rows[1].tags == ["Client"])
        #expect(rows[0].tags == nil)
        let inlineJSON = try DictionaryCLIFixture.json(inline)
        #expect(!inlineJSON.contains(id(1).uuidString))
        #expect(inlineJSON.contains("matching_threshold"))

        let target = fixture.root.appendingPathComponent("export.json")
        let (dry, _) = try export(fixture, ["--output", target.path, "--dry-run"])
        #expect(!dry.written)
        #expect(dry.words?.map(\.word) == ["zebra", "Caivex", "plinth arcade"])
        #expect(!FileManager.default.fileExists(atPath: target.path))

        let (written, _) = try export(fixture, ["--output", target.path])
        #expect(written.written)
        #expect(written.words == nil)
        #expect(try Data(contentsOf: target) == CustomWordDictionaryCodec.encode(current))

        let taken = try writeFile(fixture, "taken.json", "keep me")
        let error = cliError { _ = try export(fixture, ["--output", taken.path]) }
        #expect(error?.errorBody.code == "invalid_input")
        #expect(error?.exitCode == 4)
        let dryOverTaken = cliError { _ = try export(fixture, ["--output", taken.path, "--dry-run"]) }
        #expect(dryOverTaken?.errorBody.code == "invalid_input")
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
        #expect(try fixture.configBytes() == other)
        #expect(try fixture.configFiles() == ["config.json"])
        #expect(probe.notices == 0)
    }

    @Test("a config without the key stores the built-in default with the change, and an unreadable dictionary refuses every write")
    func defaultAndUnreadableDictionary() throws {
        let absent = try DictionaryCLIFixture()
        defer { absent.remove() }
        let probe = DictionaryWriteProbe()
        let (payload, warnings) = try add(absent, probe, ["Nova"])
        #expect(payload.usesBuiltInDefault)
        #expect(payload.added.map(\.word) == ["Nova"])
        #expect(try stored(absent).map(\.word) == ["muesli", "Nova"])
        #expect(warnings.contains { $0.contains("built-in default") })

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

        #expect(outputs.count >= 7)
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
            guard let snapshot = try? DictionaryConfigFile.read(fixture.configURL) else { return }
            _ = try? DictionaryConfigFile.write(snapshot.words + [CustomWord(word: "nova", replacement: "Nova")], over: snapshot)
        }

        let error = try #require(cliError { _ = try add(fixture, probe, ["Nova"]) })
        #expect(error.errorBody.code == "invalid_input")
        #expect(error.exitCode == 4)
        #expect(error.errorBody.message.contains("already in the dictionary"))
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

    @Test("a command that changes nothing writes nothing, makes no backup and posts no notice")
    func noChangeWritesNothing() throws {
        let fixture = try DictionaryCLIFixture(words: words)
        defer { fixture.remove() }
        let probe = DictionaryWriteProbe()
        let before = try fixture.configBytes()

        let (payload, warnings) = try edit(fixture, probe, ["zebra", "--threshold", "85"])

        #expect(!payload.changed)
        #expect(!payload.written)
        #expect(payload.backupPath == nil)
        #expect(warnings.contains { $0.contains("nothing was written") })
        #expect(probe.notices == 0)
        #expect(try fixture.configBytes() == before)
        #expect(try fixture.configFiles() == ["config.json"])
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
