// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary Config File Tests
// ───────────────────────────────────────────────────────────────
import Foundation
@testable import MuesliCore
import Testing
@testable import MuesliCLI
@testable import MuesliNativeApp

/// The dictionary writer changes one key of a config file the app also writes.
/// Every test works on a temporary support folder with an invented config, never
/// on the operator's settings.
@Suite("Dictionary config file")
struct DictionaryConfigFileTests {
    private struct Fixture {
        let root: URL
        let config: URL
        let prefix: Data
        let suffix: Data
        let original: Data

        func remove() { try? FileManager.default.removeItem(at: root) }

        func files() throws -> [String] {
            try FileManager.default.contentsOfDirectory(atPath: root.path).sorted()
        }

        func mode(_ url: URL) throws -> Int {
            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            return try #require(attributes[.posixPermissions] as? Int)
        }
    }

    private static let storedWords = """
    [
        {
          "id" : "00000000-0000-0000-0000-00000000000A",
          "matching_threshold" : 0.85,
          "replacement" : "Zentrabox",
          "word" : "zentrabox"
        }
      ]
    """

    /// A key the fixture places after custom_words, so a writer that truncates or
    /// rewrites the bytes behind the dictionary loses this exact line.
    private static let tailSentinelLine = "  \"tail_sentinel\" : \"SENTINEL-AFTER-DICTIONARY-0002\",\n"

    /// Other keys hold values a JSON round trip would rewrite: a trailing zero, an
    /// exponent, an escaped slash and an escaped letter. Only a write that leaves
    /// their bytes alone keeps them as they are.
    private func fixture(words: String? = DictionaryConfigFileTests.storedWords) throws -> Fixture {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("muesli-dictionary-config-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let head = """
        {
          "anthropic_sentinel" : "SENTINEL-ANTHROPIC-0001",
          "auto_record" : true,

        """
        let tail = Self.tailSentinelLine + """
          "nested" : {
            "list" : [1, 2.50, 1.0e2, false, null],
            "path" : "a\\/b",
            "text" : "caf\\u00e9"
          },
          "unknown_future_key" : 42
        }

        """
        let prefix: String
        let suffix: String
        if let words {
            prefix = head + "  \"custom_words\" : "
            suffix = ",\n" + tail
            try Data((prefix + words + suffix).utf8).write(to: root.appendingPathComponent("config.json"))
        } else {
            prefix = head
            suffix = tail
            try Data((head + tail).utf8).write(to: root.appendingPathComponent("config.json"))
        }
        let config = root.appendingPathComponent("config.json")
        return Fixture(root: root, config: config, prefix: Data(prefix.utf8), suffix: Data(suffix.utf8), original: try Data(contentsOf: config))
    }

    private func adding(_ word: String, to words: [CustomWord]) -> [CustomWord] {
        words + [CustomWord(word: word, replacement: word, addedAt: Date(timeIntervalSince1970: 1_800_000_000))]
    }

    private func otherKeys(_ data: Data) throws -> NSDictionary {
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return NSDictionary(dictionary: object.filter { $0.key != DictionaryConfigFile.key })
    }

    /// The backup name carries the local wall clock time by design, the time the
    /// operator sees beside the folder, and the writer takes no zone a test could
    /// set without changing the zone of the whole test process. So the expected
    /// name is spelled out from the local calendar's components with no date
    /// formatter: a changed format gives another name, and so does a stamp in UTC
    /// on any host whose zone is not UTC.
    private func expectedStamp(_ date: Date) throws -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return String(
            format: "%04d-%02d-%02d-%02d%02d%02d",
            try #require(parts.year), try #require(parts.month), try #require(parts.day),
            try #require(parts.hour), try #require(parts.minute), try #require(parts.second)
        )
    }

    /// True only when the body throws the malformed result refusal, not any other error.
    private func throwsMalformedResult(_ body: () throws -> Void) -> Bool {
        do {
            try body()
            return false
        } catch DictionaryConfigFileError.malformedResult {
            return true
        } catch {
            return false
        }
    }

    @Test("a write replaces only the dictionary, and every other byte of the file stays as it was")
    func writeChangesOnlyTheDictionary() throws {
        let world = try fixture()
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)
        #expect(snapshot.state == .stored)
        #expect(snapshot.words.map(\.word) == ["zentrabox"])

        let result = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot)
        let written = try Data(contentsOf: world.config)

        #expect(written.starts(with: world.prefix))
        #expect(written.suffix(world.suffix.count) == world.suffix)
        #expect(try otherKeys(written) == otherKeys(world.original))
        let afterDictionary = try #require(String(decoding: written, as: UTF8.self).components(separatedBy: "\"custom_words\"").last)
        #expect(afterDictionary.contains(Self.tailSentinelLine))
        #expect(result.before == snapshot.words)
        #expect(result.after.map(\.word) == ["zentrabox", "Quellmark"])
        #expect(result.after[0] == snapshot.words[0])
        #expect(try DictionaryConfigFile.read(world.config).words == result.after)
    }

    @Test("the file keeps mode 0600 after a write, and so does its backup")
    func writeKeepsModeOwnerOnly() throws {
        let world = try fixture()
        defer { world.remove() }
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: world.config.path)
        let snapshot = try DictionaryConfigFile.read(world.config)

        let result = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot)

        #expect(try world.mode(world.config) == 0o600)
        #expect(try world.mode(result.backupURL) == 0o600)
    }

    @Test("a write first saves the file as it was to a dated backup beside config.json and names it")
    func writeSavesDatedBackupFirst() throws {
        let world = try fixture()
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)
        let now = Date(timeIntervalSince1970: 1_800_000_123)

        let result = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot, now: now)

        #expect(result.configURL == world.config)
        #expect(result.backupURL.deletingLastPathComponent().standardizedFileURL == world.root.standardizedFileURL)
        let stamp = try expectedStamp(now)
        #expect(result.backupURL.lastPathComponent == "config-backup-\(stamp).json")
        #expect(try Data(contentsOf: result.backupURL) == world.original)
        #expect(try world.files() == ["config.json", result.backupURL.lastPathComponent].sorted())
    }

    /// Checked from inside the swap hook, so a backup made only after the swap,
    /// which a look at the folder afterwards cannot tell apart, is caught.
    @Test("the backup holds the old bytes before the swap replaces config.json")
    func backupExistsBeforeTheSwap() throws {
        let world = try fixture()
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)
        let now = Date(timeIntervalSince1970: 1_800_000_123)
        let stamp = try expectedStamp(now)
        let backupName = "config-backup-\(stamp).json"
        var backupAtSwap: Data?
        var configAtSwap: Data?

        let result = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot, now: now, beforeSwap: {
            backupAtSwap = try? Data(contentsOf: world.root.appendingPathComponent(backupName))
            configAtSwap = try? Data(contentsOf: world.config)
        })

        #expect(backupAtSwap == world.original)
        #expect(configAtSwap == world.original)
        #expect(result.backupURL.lastPathComponent == backupName)
        #expect(result.verified)
    }

    /// The read and the read back decode only one of the two lists, so a write
    /// that spliced one of them could still report itself verified.
    @Test("a config.json holding custom_words twice is refused, unchanged and without a backup")
    func duplicateKeyIsRefused() throws {
        let world = try fixture()
        defer { world.remove() }
        let doubled = Data((String(decoding: world.prefix, as: UTF8.self)
            + Self.storedWords + ",\n  \"custom_words\" : [ ]"
            + String(decoding: world.suffix, as: UTF8.self)).utf8)
        try doubled.write(to: world.config)
        let snapshot = try DictionaryConfigFile.read(world.config)
        let words = adding("Quellmark", to: snapshot.words)

        #expect(throws: DictionaryConfigFileError.duplicateKey) {
            try DictionaryConfigFile.render(words, over: snapshot)
        }
        #expect(throws: DictionaryConfigFileError.duplicateKey) {
            try DictionaryConfigFile.write(words, over: snapshot)
        }
        #expect(try Data(contentsOf: world.config) == doubled)
        #expect(try world.files() == ["config.json"])
    }

    @Test("two writes in the same second never overwrite a backup")
    func backupNamesNeverCollide() throws {
        let world = try fixture()
        defer { world.remove() }
        let now = Date(timeIntervalSince1970: 1_800_000_123)
        let first = try DictionaryConfigFile.read(world.config)
        let firstWrite = try DictionaryConfigFile.write(adding("Quellmark", to: first.words), over: first, now: now)
        let second = try DictionaryConfigFile.read(world.config)
        let secondWrite = try DictionaryConfigFile.write(adding("Vortiplex", to: second.words), over: second, now: now)

        #expect(firstWrite.backupURL != secondWrite.backupURL)
        let stamp = try expectedStamp(now)
        #expect(secondWrite.backupURL.lastPathComponent == "config-backup-\(stamp)-2.json")
        #expect(try Data(contentsOf: firstWrite.backupURL) == world.original)
        #expect(try Data(contentsOf: secondWrite.backupURL) == second.bytes)
        #expect(try world.files().count == 3)
    }

    @Test("a file changed since the read stops the write, and nothing is written")
    func changedFileStopsTheWrite() throws {
        let world = try fixture()
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)
        let appSave = Data(String(decoding: world.original, as: UTF8.self).replacingOccurrences(of: "\"auto_record\" : true", with: "\"auto_record\" : false").utf8)

        #expect(throws: DictionaryConfigFileError.configChanged) {
            try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot, beforeSwap: {
                try? appSave.write(to: world.config)
            })
        }
        #expect(try Data(contentsOf: world.config) == appSave)
        #expect(try world.files() == ["config.json"])
    }

    @Test("a result that would not decode as a dictionary is refused before the swap")
    func malformedResultRefusedBeforeSwap() throws {
        let world = try fixture()
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)
        let broken: [Data] = [Data("[{\"word\": 7}]".utf8), Data("[{".utf8), Data("{\"word\": \"x\"}".utf8)]

        let changed = adding("Quellmark", to: snapshot.words)
        #expect(changed != snapshot.words)

        for bytes in broken {
            let label = String(decoding: bytes, as: UTF8.self)
            #expect(throwsMalformedResult { _ = try DictionaryConfigFile.write(changed, over: snapshot, encodingWith: { _ in bytes }) }, "\(label)")
            #expect(throwsMalformedResult { _ = try DictionaryConfigFile.render(changed, over: snapshot, encodingWith: { _ in bytes }) }, "\(label)")
        }
        #expect(try Data(contentsOf: world.config) == world.original)
        #expect(try world.files() == ["config.json"])
    }

    @Test("a config without the key gives the app's built-in default, flagged, and the first write stores it with the change")
    func absentKeyGivesBuiltInDefault() throws {
        let world = try fixture(words: nil)
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)
        let app = AppConfig().customWords

        #expect(snapshot.state == .absentKey)
        #expect(snapshot.usesBuiltInDefault)
        #expect(snapshot.words.map(\.word) == app.map(\.word))
        #expect(snapshot.words.map(\.replacement) == app.map(\.replacement))
        #expect(snapshot.words.map(\.matchingThreshold) == app.map(\.matchingThreshold))
        #expect(snapshot.words.map(\.tags) == app.map(\.tags))
        #expect(snapshot.words.map(\.addedAt) == app.map(\.addedAt))

        let result = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot)
        let written = try Data(contentsOf: world.config)
        let reread = try DictionaryConfigFile.read(world.config)

        #expect(reread.state == .stored)
        #expect(reread.words == result.after)
        #expect(reread.words.map(\.word) == app.map(\.word) + ["Quellmark"])
        #expect(try otherKeys(written) == otherKeys(world.original))
        // The dictionary goes in after the last value, so every original byte before that point and
        // the closing bytes behind it stay as they were, with only the new member between them.
        let insertAt = world.original.count - 3
        #expect(written.starts(with: world.original.prefix(insertAt)))
        #expect(written.suffix(3) == world.original.suffix(3))
        #expect(String(decoding: world.original.suffix(3), as: UTF8.self) == "\n}\n")
        #expect(written.count > world.original.count)
    }

    @Test("a stored dictionary that does not decode shows the default, flagged, and refuses every write")
    func undecodableStoredDictionaryRefusesWrites() throws {
        let world = try fixture(words: "[{\"replacement\" : \"no word here\"}]")
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)

        #expect(snapshot.state == .undecodable)
        #expect(snapshot.usesBuiltInDefault)
        #expect(snapshot.words.map(\.word) == AppConfig().customWords.map(\.word))
        #expect(throws: DictionaryConfigFileError.storedDictionaryUndecodable) {
            try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot)
        }
        #expect(try Data(contentsOf: world.config) == world.original)
        #expect(try world.files() == ["config.json"])
    }

    @Test("a support folder without config.json is refused, never invented")
    func missingConfigIsRefused() throws {
        let world = try fixture()
        defer { world.remove() }
        let missing = world.root.appendingPathComponent("elsewhere/config.json")

        #expect(throws: DictionaryConfigFileError.configMissing(path: missing.path)) {
            try DictionaryConfigFile.read(missing)
        }
        #expect(!FileManager.default.fileExists(atPath: missing.path))
        #expect(DictionaryConfigFile.configURL(supportDirectory: world.root) == world.config)
    }

    @Test("a threshold outside 70 to 95 percent is refused, never clamped")
    func thresholdOutsideRangeIsRefused() throws {
        #expect(try DictionaryConfigFile.threshold(percent: 70) == CustomWord.thresholdRange.lowerBound)
        #expect(try DictionaryConfigFile.threshold(percent: 95) == CustomWord.thresholdRange.upperBound)
        #expect(try DictionaryConfigFile.threshold(percent: 85) == 0.85)
        for percent in [69.0, 69.9, 95.1, 96.0, 0, -80, .nan] {
            #expect(throws: DictionaryConfigFileError.self) { try DictionaryConfigFile.threshold(percent: percent) }
        }

        let world = try fixture()
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)
        var words = snapshot.words
        words[0].matchingThreshold = 0.96
        #expect(throws: DictionaryConfigFileError.thresholdOutOfRange(percent: 96, word: "zentrabox")) {
            try DictionaryConfigFile.write(words, over: snapshot)
        }
        #expect(try Data(contentsOf: world.config) == world.original)
        #expect(try world.files() == ["config.json"])
    }

    /// A hand edit or an older build can leave a threshold outside 70 to 95 in the file. A change
    /// to other words must still write, and must not name a word it never touched.
    @Test("a stored threshold outside 70 to 95 percent does not block a change to other words")
    func storedThresholdOutsideRangeDoesNotBlockOtherWords() throws {
        let world = try fixture(words: """
        [
            {
              "id" : "00000000-0000-0000-0000-00000000000A",
              "matching_threshold" : 0.5,
              "replacement" : "Zentrabox",
              "word" : "zentrabox"
            },
            {
              "id" : "00000000-0000-0000-0000-00000000000B",
              "matching_threshold" : 0.99,
              "word" : "Varnholt"
            },
            {
              "id" : "00000000-0000-0000-0000-00000000000C",
              "matching_threshold" : 0.85,
              "word" : "Okapi"
            }
          ]
        """)
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)
        let stored = snapshot.words

        let added = try DictionaryConfigFile.render(adding("Quellmark", to: stored), over: snapshot)
        #expect(added.after.map(\.word) == ["zentrabox", "Varnholt", "Okapi", "Quellmark"])
        let removed = try DictionaryConfigFile.render(Array(stored.dropLast()), over: snapshot)
        #expect(removed.after.map(\.word) == ["zentrabox", "Varnholt"])
        var edited = stored
        edited[2].replacement = "Okapi Inc"
        let result = try DictionaryConfigFile.write(edited, over: snapshot)
        #expect(result.verified)
        #expect(result.after.map(\.matchingThreshold) == stored.map(\.matchingThreshold))
    }

    @Test("after the swap the file's dictionary is read back, so an overwrite right after it is seen")
    func readBackSeesAnOverwrite() throws {
        let world = try fixture()
        defer { world.remove() }
        let snapshot = try DictionaryConfigFile.read(world.config)

        let clean = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot)
        #expect(clean.verified)
        #expect(clean.readBack == clean.after)
        #expect(DictionaryConfigFile.readBack(world.config) == clean.after)

        let next = try DictionaryConfigFile.read(world.config)
        let overwritten = try DictionaryConfigFile.write(adding("Vortiplex", to: next.words), over: next, afterSwap: {
            try? world.original.write(to: world.config)
        })
        #expect(!overwritten.verified)
        #expect(overwritten.readBack?.map(\.word) == ["zentrabox"])
        #expect(overwritten.after.map(\.word) == ["zentrabox", "Quellmark", "Vortiplex"])
    }

    @Test("the two write refusals of the command line have their own codes and exit codes")
    func refusalsHaveTheirOwnExitCodes() {
        let changed = CLIError.configChanged("changed", fix: "retry")
        let overwritten = CLIError.configOverwritten("overwritten", fix: "Close Muesli, then run the command again")

        #expect(changed.errorBody.code == "config_changed")
        #expect(overwritten.errorBody.code == "config_overwritten")
        #expect(overwritten.errorBody.fix == "Close Muesli, then run the command again")
        #expect(changed.exitCode == 7)
        #expect(overwritten.exitCode == 8)
        let existing: [CLIError] = [.invalidInput("x"), .notFound("x"), .databaseUnavailable("x"), .databaseError("x")]
        #expect(Set(existing.map(\.exitCode)).isDisjoint(with: [changed.exitCode, overwritten.exitCode]))
    }

    @Test("a config.json that is a link keeps the link, and the write and its backup land beside the file it points to")
    func symlinkedConfigKeepsItsLink() throws {
        let world = try fixture()
        defer { world.remove() }
        let elsewhere = world.root.appendingPathComponent("kept", isDirectory: true)
        try FileManager.default.createDirectory(at: elsewhere, withIntermediateDirectories: true)
        let target = elsewhere.appendingPathComponent("config.json")
        try FileManager.default.moveItem(at: world.config, to: target)
        try FileManager.default.createSymbolicLink(at: world.config, withDestinationURL: target)

        let snapshot = try DictionaryConfigFile.read(world.config)
        let result = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot)

        let link = try FileManager.default.destinationOfSymbolicLink(atPath: world.config.path)
        #expect(URL(fileURLWithPath: link).standardizedFileURL.resolvingSymlinksInPath() == target.standardizedFileURL.resolvingSymlinksInPath())
        #expect(DictionaryConfigFile.readBack(target)?.map(\.word) == ["zentrabox", "Quellmark"])
        #expect(result.verified)
        #expect(result.backupURL.deletingLastPathComponent().resolvingSymlinksInPath() == elsewhere.resolvingSymlinksInPath())
        #expect(try Data(contentsOf: result.backupURL) == world.original)
    }

    @Test("a config.json that starts with a byte order mark is written, and the mark and the other bytes stay")
    func byteOrderMarkIsKept() throws {
        let world = try fixture()
        defer { world.remove() }
        let marked = Data([0xEF, 0xBB, 0xBF]) + world.original
        try marked.write(to: world.config)

        let snapshot = try DictionaryConfigFile.read(world.config)
        #expect(snapshot.state == .stored)
        let result = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot)

        let written = try Data(contentsOf: world.config)
        #expect(written.starts(with: Data([0xEF, 0xBB, 0xBF]) + world.prefix))
        #expect(written.suffix(world.suffix.count) == world.suffix)
        #expect(result.verified)
    }

    @Test("an empty config object gets the dictionary key with the built-in default and the change")
    func emptyObjectGetsTheKey() throws {
        let world = try fixture()
        defer { world.remove() }
        for body in ["{}", "{\n}\n", "{ }"] {
            try Data(body.utf8).write(to: world.config)
            let snapshot = try DictionaryConfigFile.read(world.config)
            #expect(snapshot.state == .absentKey, "\(body)")
            let result = try DictionaryConfigFile.write(adding("Quellmark", to: snapshot.words), over: snapshot)
            #expect(result.verified, "\(body)")
            let object = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: world.config)) as? [String: Any])
            #expect(Array(object.keys) == [DictionaryConfigFile.key], "\(body)")
            #expect(DictionaryConfigFile.readBack(world.config)?.map(\.word) == ["muesli", "Quellmark"], "\(body)")
        }
    }
}
