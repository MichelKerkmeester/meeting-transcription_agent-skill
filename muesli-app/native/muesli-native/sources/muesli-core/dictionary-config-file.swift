// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary Config File
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Darwin
import Foundation

// MARK: - 2. DICTIONARY CONFIG FILE ERROR
public enum DictionaryConfigFileError: Error, Equatable, LocalizedError {
    case configMissing(path: String)
    case notJSONObject(path: String)
    case duplicateKey
    case storedDictionaryUndecodable
    case thresholdOutOfRange(percent: Double, word: String?)
    case malformedResult(String)
    case configChanged
    case ioFailure(String)

    public var errorDescription: String? {
        switch self {
        case let .configMissing(path):
            return "No config.json exists at \(path)."
        case let .notJSONObject(path):
            return "\(path) is not a JSON object."
        case .duplicateKey:
            return "config.json holds the key custom_words more than once."
        case .storedDictionaryUndecodable:
            return "The dictionary stored in config.json cannot be read, so Muesli shows its built-in default instead."
        case let .thresholdOutOfRange(percent, word):
            let value = percent.isFinite ? String(format: "%g", percent) : "\(percent)"
            let subject = word.map { "The threshold of \($0)" } ?? "A threshold"
            return "\(subject) is \(value) percent, outside 70 to 95 percent."
        case let .malformedResult(reason):
            return "The new config.json would not hold a readable dictionary: \(reason)"
        case .configChanged:
            return "config.json changed after it was read, so nothing was written."
        case let .ioFailure(reason):
            return reason
        }
    }
}

// MARK: - 3. DICTIONARY CONFIG SNAPSHOT
/// The bytes of a config file as read, and the dictionary Muesli would show for them.
public struct DictionaryConfigSnapshot: Equatable, Sendable {
    /// Where the words came from. Muesli shows its built-in default list both when
    /// the key is absent and when its value does not decode.
    public enum State: String, Equatable, Sendable {
        case stored
        case absentKey
        case undecodable
    }

    public let url: URL
    public let bytes: Data
    public let words: [CustomWord]
    public let state: State

    public var usesBuiltInDefault: Bool { state != .stored }

    public init(url: URL, bytes: Data, words: [CustomWord], state: State) {
        self.url = url
        self.bytes = bytes
        self.words = words
        self.state = state
    }
}

// MARK: - 4. DICTIONARY CONFIG RENDER
/// The whole file a write would put in place, and the dictionary it holds.
public struct DictionaryConfigRender: Equatable, Sendable {
    public let bytes: Data
    public let before: [CustomWord]
    public let after: [CustomWord]

    public init(bytes: Data, before: [CustomWord], after: [CustomWord]) {
        self.bytes = bytes
        self.before = before
        self.after = after
    }
}

// MARK: - 5. DICTIONARY CONFIG WRITE
/// A finished write. `readBack` is the dictionary decoded from the file after the
/// swap, so a caller can tell when another writer replaced the file right after it.
public struct DictionaryConfigWrite: Equatable, Sendable {
    public let configURL: URL
    public let backupURL: URL
    public let before: [CustomWord]
    public let after: [CustomWord]
    public let readBack: [CustomWord]?

    public var verified: Bool { readBack == after }

    public init(configURL: URL, backupURL: URL, before: [CustomWord], after: [CustomWord], readBack: [CustomWord]?) {
        self.configURL = configURL
        self.backupURL = backupURL
        self.before = before
        self.after = after
        self.readBack = readBack
    }
}

// MARK: - 6. DICTIONARY CONFIG FILE
/// Reads and writes the `custom_words` key of Muesli's `config.json`. The app
/// writes the same file, so a write changes the bytes of that one value only,
/// keeps a dated backup, refuses when the file changed since it was read and
/// checks the result decodes before it replaces the file.
public enum DictionaryConfigFile {
    public static let key = "custom_words"

    /// The list Muesli shows when the key is absent or does not decode. It must
    /// match the default of the app's config, which a test compares.
    public static var builtInDefaultWords: [CustomWord] {
        [CustomWord(word: "muesli", replacement: "muesli")]
    }

    public static func configURL(supportDirectory: URL) -> URL {
        supportDirectory.appendingPathComponent("config.json")
    }

    // MARK: - 6.1 READ
    /// Reads the file a link named config.json points to, so the swap replaces that file and
    /// the link the operator made stays a link.
    public static func read(_ linkOrFile: URL) throws -> DictionaryConfigSnapshot {
        let configURL = followingLinks(linkOrFile)
        let bytes: Data
        do {
            bytes = try Data(contentsOf: configURL)
        } catch {
            if !FileManager.default.fileExists(atPath: configURL.path) {
                throw DictionaryConfigFileError.configMissing(path: configURL.path)
            }
            throw DictionaryConfigFileError.ioFailure(error.localizedDescription)
        }
        guard let object = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any] else {
            throw DictionaryConfigFileError.notJSONObject(path: configURL.path)
        }
        guard object[key] != nil else {
            return DictionaryConfigSnapshot(url: configURL, bytes: bytes, words: builtInDefaultWords, state: .absentKey)
        }
        guard let words = storedWords(in: bytes) else {
            return DictionaryConfigSnapshot(url: configURL, bytes: bytes, words: builtInDefaultWords, state: .undecodable)
        }
        return DictionaryConfigSnapshot(url: configURL, bytes: bytes, words: words, state: .stored)
    }

    /// The dictionary the file holds now, decoded the way the app decodes it, or
    /// nil when the file, the key or its value cannot be read.
    public static func readBack(_ configURL: URL) -> [CustomWord]? {
        (try? Data(contentsOf: configURL)).flatMap(storedWords(in:))
    }

    /// A threshold typed as a percent, refused outside the range the app supports
    /// instead of clamped, so the stored value is always the one that was typed.
    public static func threshold(percent: Double) throws -> Double {
        let range = (CustomWord.thresholdRange.lowerBound * 100).rounded()...(CustomWord.thresholdRange.upperBound * 100).rounded()
        guard range.contains(percent) else {
            throw DictionaryConfigFileError.thresholdOutOfRange(percent: percent, word: nil)
        }
        return percent / 100
    }

    // MARK: - 6.2 RENDER
    /// The file a write of `words` would produce, checked and not written. A dry
    /// run uses it so it refuses exactly what the write would refuse.
    public static func render(_ words: [CustomWord], over snapshot: DictionaryConfigSnapshot) throws -> DictionaryConfigRender {
        try render(words, over: snapshot, encodingWith: encodeWords)
    }

    static func render(
        _ words: [CustomWord],
        over snapshot: DictionaryConfigSnapshot,
        encodingWith encode: ([CustomWord]) throws -> Data
    ) throws -> DictionaryConfigRender {
        guard snapshot.state != .undecodable else { throw DictionaryConfigFileError.storedDictionaryUndecodable }
        for word in words where !CustomWord.thresholdRange.contains(word.matchingThreshold) {
            throw DictionaryConfigFileError.thresholdOutOfRange(percent: (word.matchingThreshold * 100).rounded(), word: word.word)
        }
        let value: Data
        do { value = try encode(words) } catch { throw DictionaryConfigFileError.malformedResult(error.localizedDescription) }

        let source = [UInt8](snapshot.bytes)
        guard let layout = TopLevelObject(source) else { throw DictionaryConfigFileError.notJSONObject(path: snapshot.url.path) }
        let found = layout.members.filter { $0.key == key }
        guard found.count <= 1 else { throw DictionaryConfigFileError.duplicateKey }

        let output: [UInt8]
        if let member = found.first {
            let indent = layout.indent(of: member)
            output = Array(source[..<member.valueStart]) + indented(value, indent) + Array(source[member.valueEnd...])
        } else if let last = layout.members.last {
            let indent = layout.indent(of: last)
            let inserted = Array(",\n\(indent)\"\(key)\" : ".utf8) + indented(value, indent)
            output = Array(source[..<last.valueEnd]) + inserted + Array(source[last.valueEnd...])
        } else {
            let inserted = Array("\n  \"\(key)\" : ".utf8) + indented(value, "  ") + Array("\n".utf8)
            output = Array(source[...layout.openBrace]) + inserted + Array(source[(layout.openBrace + 1)...])
        }

        let bytes = Data(output)
        guard let object = (try? JSONSerialization.jsonObject(with: bytes)) as? [String: Any] else {
            throw DictionaryConfigFileError.malformedResult("the file is not a JSON object.")
        }
        guard let after = storedWords(in: bytes) else {
            throw DictionaryConfigFileError.malformedResult("custom_words does not decode as a dictionary.")
        }
        let original = (try? JSONSerialization.jsonObject(with: snapshot.bytes)) as? [String: Any] ?? [:]
        guard NSDictionary(dictionary: object.filter { $0.key != key }) == NSDictionary(dictionary: original.filter { $0.key != key }) else {
            throw DictionaryConfigFileError.malformedResult("another key would change.")
        }
        return DictionaryConfigRender(bytes: bytes, before: snapshot.words, after: after)
    }

    // MARK: - 6.3 WRITE
    /// Writes `words` as the dictionary of the file `snapshot` was read from. The
    /// backup is made first, the file is replaced atomically with mode 0600 and
    /// only when it still holds the bytes that were read. The closures let a
    /// test change the file just before and just after the swap.
    public static func write(
        _ words: [CustomWord],
        over snapshot: DictionaryConfigSnapshot,
        now: Date = Date(),
        beforeSwap: () -> Void = {},
        afterSwap: () -> Void = {}
    ) throws -> DictionaryConfigWrite {
        try write(words, over: snapshot, now: now, encodingWith: encodeWords, beforeSwap: beforeSwap, afterSwap: afterSwap)
    }

    static func write(
        _ words: [CustomWord],
        over snapshot: DictionaryConfigSnapshot,
        now: Date = Date(),
        encodingWith encode: ([CustomWord]) throws -> Data,
        beforeSwap: () -> Void = {},
        afterSwap: () -> Void = {}
    ) throws -> DictionaryConfigWrite {
        let rendered = try render(words, over: snapshot, encodingWith: encode)
        let folder = snapshot.url.deletingLastPathComponent()
        let backup = try createBackup(of: snapshot.bytes, in: folder, now: now)
        let temporary = folder.appendingPathComponent(".config.json.\(UUID().uuidString).tmp")
        do {
            try createFile(temporary, bytes: rendered.bytes)
        } catch {
            unlink(backup.path)
            throw error
        }

        beforeSwap()
        guard (try? Data(contentsOf: snapshot.url)) == snapshot.bytes else {
            unlink(temporary.path)
            unlink(backup.path)
            throw DictionaryConfigFileError.configChanged
        }
        guard rename(temporary.path, snapshot.url.path) == 0 else {
            let reason = String(cString: strerror(errno))
            unlink(temporary.path)
            throw DictionaryConfigFileError.ioFailure("config.json could not be replaced: \(reason)")
        }
        afterSwap()

        return DictionaryConfigWrite(
            configURL: snapshot.url,
            backupURL: backup,
            before: rendered.before,
            after: rendered.after,
            readBack: readBack(snapshot.url)
        )
    }

    // MARK: - 6.4 HELPERS
    private static func followingLinks(_ url: URL) -> URL {
        var current = url
        for _ in 0..<16 {
            guard let destination = try? FileManager.default.destinationOfSymbolicLink(atPath: current.path) else { return current }
            current = destination.hasPrefix("/")
                ? URL(fileURLWithPath: destination)
                : current.deletingLastPathComponent().appendingPathComponent(destination).standardizedFileURL
        }
        return current
    }

    private static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]

    private struct KeyShape: Decodable {
        let customWords: [CustomWord]

        enum CodingKeys: String, CodingKey {
            case customWords = "custom_words"
        }
    }

    /// A leading byte order mark is skipped, as the JSON reader of the app skips it.
    private static func storedWords(in bytes: Data) -> [CustomWord]? {
        let body = bytes.starts(with: byteOrderMark) ? Data(bytes.dropFirst(byteOrderMark.count)) : bytes
        return try? JSONDecoder().decode(KeyShape.self, from: body).customWords
    }

    private static func encodeWords(_ words: [CustomWord]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(words)
    }

    /// Indents every line after the first, so a value set into a pretty printed
    /// object lines up with the key it belongs to. JSON strings hold no raw line
    /// breaks, so only whitespace between tokens changes.
    private static func indented(_ value: Data, _ indent: String) -> [UInt8] {
        guard !indent.isEmpty else { return [UInt8](value) }
        var result: [UInt8] = []
        for byte in value {
            result.append(byte)
            if byte == UInt8(ascii: "\n") { result += Array(indent.utf8) }
        }
        return result
    }

    private static func backupName(stamp: String, attempt: Int) -> String {
        attempt == 1 ? "config-backup-\(stamp).json" : "config-backup-\(stamp)-\(attempt).json"
    }

    /// The backup carries the time to the second, like the install backup carries
    /// it to the minute, and a counter when two writes share a second. It is
    /// created exclusively, so an earlier backup is never overwritten.
    private static func createBackup(of bytes: Data, in folder: URL, now: Date) throws -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        let stamp = formatter.string(from: now)
        for attempt in 1...1000 {
            let url = folder.appendingPathComponent(backupName(stamp: stamp, attempt: attempt))
            do {
                try createFile(url, bytes: bytes)
                return url
            } catch CreateFileError.exists {
                continue
            }
        }
        throw DictionaryConfigFileError.ioFailure("No free backup name for \(stamp) in \(folder.path).")
    }

    private enum CreateFileError: Error {
        case exists
    }

    /// Creates a new file readable by its owner only from the first byte, and
    /// fails rather than replace a file that already exists.
    private static func createFile(_ url: URL, bytes: Data) throws {
        let descriptor = open(url.path, O_WRONLY | O_CREAT | O_EXCL, mode_t(0o600))
        guard descriptor >= 0 else {
            if errno == EEXIST { throw CreateFileError.exists }
            throw DictionaryConfigFileError.ioFailure("\(url.lastPathComponent) could not be created: \(String(cString: strerror(errno)))")
        }
        var failure: Int32 = 0
        bytes.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let written = Darwin.write(descriptor, buffer.baseAddress! + offset, buffer.count - offset)
                if written < 0 {
                    if errno == EINTR { continue }
                    failure = errno
                    return
                }
                offset += written
            }
        }
        if failure == 0, fsync(descriptor) != 0 { failure = errno }
        close(descriptor)
        guard failure == 0 else {
            unlink(url.path)
            throw DictionaryConfigFileError.ioFailure("\(url.lastPathComponent) could not be written: \(String(cString: strerror(failure)))")
        }
    }
}

// MARK: - 7. TOP LEVEL OBJECT
/// The byte ranges of the members of a JSON object, so one value can be replaced
/// while every other byte of the file stays as it was. It runs only on bytes
/// `JSONSerialization` already accepted as an object.
private struct TopLevelObject {
    struct Member {
        let keyStart: Int
        let key: String
        let valueStart: Int
        let valueEnd: Int
    }

    let bytes: [UInt8]
    let openBrace: Int
    let members: [Member]

    init?(_ bytes: [UInt8]) {
        self.bytes = bytes
        // A byte order mark before the object stays in the file and is not part of the JSON.
        var index = Self.skipSpace(bytes, bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? 3 : 0)
        guard index < bytes.count, bytes[index] == UInt8(ascii: "{") else { return nil }
        openBrace = index
        index = Self.skipSpace(bytes, index + 1)
        var members: [Member] = []
        if index < bytes.count, bytes[index] == UInt8(ascii: "}") {
            self.members = []
            return
        }
        while true {
            index = Self.skipSpace(bytes, index)
            guard index < bytes.count, bytes[index] == UInt8(ascii: "\""),
                  let keyEnd = Self.stringEnd(bytes, index),
                  let key = (try? JSONSerialization.jsonObject(with: Data(bytes[index..<keyEnd]), options: .fragmentsAllowed)) as? String
            else { return nil }
            let keyStart = index
            index = Self.skipSpace(bytes, keyEnd)
            guard index < bytes.count, bytes[index] == UInt8(ascii: ":") else { return nil }
            let valueStart = Self.skipSpace(bytes, index + 1)
            guard let valueEnd = Self.valueEnd(bytes, valueStart) else { return nil }
            members.append(Member(keyStart: keyStart, key: key, valueStart: valueStart, valueEnd: valueEnd))
            index = Self.skipSpace(bytes, valueEnd)
            guard index < bytes.count else { return nil }
            if bytes[index] == UInt8(ascii: ",") {
                index += 1
                continue
            }
            guard bytes[index] == UInt8(ascii: "}") else { return nil }
            self.members = members
            return
        }
    }

    /// The spaces and tabs before a member's key when the key starts its line.
    func indent(of member: Member) -> String {
        var start = member.keyStart
        while start > 0, bytes[start - 1] == UInt8(ascii: " ") || bytes[start - 1] == UInt8(ascii: "\t") {
            start -= 1
        }
        guard start == 0 || bytes[start - 1] == UInt8(ascii: "\n") else { return "" }
        return String(decoding: bytes[start..<member.keyStart], as: UTF8.self)
    }

    private static func skipSpace(_ bytes: [UInt8], _ start: Int) -> Int {
        var index = start
        while index < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[index]) { index += 1 }
        return index
    }

    private static func stringEnd(_ bytes: [UInt8], _ start: Int) -> Int? {
        var index = start + 1
        while index < bytes.count {
            if bytes[index] == UInt8(ascii: "\\") {
                index += 2
                continue
            }
            if bytes[index] == UInt8(ascii: "\"") { return index + 1 }
            index += 1
        }
        return nil
    }

    private static func valueEnd(_ bytes: [UInt8], _ start: Int) -> Int? {
        guard start < bytes.count else { return nil }
        switch bytes[start] {
        case UInt8(ascii: "\""):
            return stringEnd(bytes, start)
        case UInt8(ascii: "{"), UInt8(ascii: "["):
            var depth = 0
            var index = start
            while index < bytes.count {
                let byte = bytes[index]
                if byte == UInt8(ascii: "\"") {
                    guard let end = stringEnd(bytes, index) else { return nil }
                    index = end
                    continue
                }
                if byte == UInt8(ascii: "{") || byte == UInt8(ascii: "[") {
                    depth += 1
                } else if byte == UInt8(ascii: "}") || byte == UInt8(ascii: "]") {
                    depth -= 1
                    if depth == 0 { return index + 1 }
                }
                index += 1
            }
            return nil
        default:
            var index = start
            while index < bytes.count, ![0x20, 0x09, 0x0A, 0x0D, 0x2C, 0x7D, 0x5D].contains(bytes[index]) { index += 1 }
            return index > start ? index : nil
        }
    }
}
