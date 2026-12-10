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
        let tail = """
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

    private func expectedStamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return formatter.string(from: date)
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
        #expect(String(decoding: written, as: UTF8.self).contains("SENTINEL-ANTHROPIC-0001"))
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
        #expect(result.backupURL.lastPathComponent == "config-backup-\(expectedStamp(now)).json")
        #expect(try Data(contentsOf: result.backupURL) == world.original)
        #expect(try world.files() == ["config.json", result.backupURL.lastPathComponent].sorted())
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
        #expect(secondWrite.backupURL.lastPathComponent == "config-backup-\(expectedStamp(now))-2.json")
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

        for bytes in broken {
            #expect(throws: DictionaryConfigFileError.self) {
                try DictionaryConfigFile.write(snapshot.words, over: snapshot, encodingWith: { _ in bytes })
            }
            #expect(throws: DictionaryConfigFileError.self) {
                try DictionaryConfigFile.render(snapshot.words, over: snapshot, encodingWith: { _ in bytes })
            }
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
        #expect(written.starts(with: world.original.prefix(world.original.count - 3)))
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
