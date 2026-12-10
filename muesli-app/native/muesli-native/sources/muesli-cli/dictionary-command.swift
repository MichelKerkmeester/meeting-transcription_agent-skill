// ───────────────────────────────────────────────────────────────
// MODULE: Dictionary Command
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import ArgumentParser
import Darwin
import Foundation
import MuesliCore

// MARK: - 2. PAYLOADS
/// One dictionary word as the commands print it. The threshold is the whole percent the
/// Dictionary screen shows, and the added date is the text config.json stores.
struct DictionaryWordRow: Encodable, Equatable {
    let id: String
    let word: String
    let replacement: String?
    let thresholdPercent: Int
    let tags: [String]
    let addedAt: String?
}

extension DictionaryWordRow {
    init(_ word: CustomWord) {
        self.init(
            id: word.id.uuidString,
            word: word.word,
            replacement: word.replacement,
            thresholdPercent: Int((word.matchingThreshold * 100).rounded()),
            tags: word.tags,
            addedAt: word.addedAt.map(CustomWord.addedAtString(from:))
        )
    }
}

struct DictionaryTagCountRow: Encodable, Equatable {
    let tag: String
    let count: Int
}

struct DictionaryListPayload: Encodable {
    let words: [DictionaryWordRow]
    let shown: Int
    let total: Int
    let countLabel: String
    let tagCounts: [DictionaryTagCountRow]
    let dictionaryState: String
    let usesBuiltInDefault: Bool
}

struct DictionaryShowPayload: Encodable {
    let word: DictionaryWordRow
    let dictionaryState: String
    let usesBuiltInDefault: Bool
}

/// One match of the dictionary in a text: its line counted from 1, the words heard, the entry
/// they matched, the text written, the similarity and whether the match was exact or fuzzy.
struct DictionaryApplyRow: Encodable, Equatable {
    let line: Int
    let heard: String
    let entry: String
    let entryID: String
    let written: String
    let similarity: Double
    let kind: String
    let changesText: Bool
}

extension DictionaryApplyRow {
    init(_ found: MeetingTranscriptDictionary.LineReplacement) {
        self.init(
            line: found.line,
            heard: found.replacement.heard,
            entry: found.replacement.entry,
            entryID: found.replacement.entryID.uuidString,
            written: found.replacement.written,
            similarity: found.replacement.similarity,
            kind: found.replacement.kind.rawValue,
            changesText: found.replacement.changesText
        )
    }
}

struct DictionaryApplyPayload: Encodable {
    let source: String
    let meetingID: Int64?
    let onlyChanged: Bool
    let lineCount: Int
    let changedLineCount: Int
    let replacements: [DictionaryApplyRow]
    let text: String
    let dictionaryState: String
    let usesBuiltInDefault: Bool
}

// MARK: - 3. DICTIONARY CLI
/// The dictionary commands as plain functions over a context, so a test runs the same code a
/// command does without a process. Every command reads `<support-dir>/config.json`; only the
/// write commands change it.
enum DictionaryCLI {
    static func configURL(_ context: CLIContext) -> URL {
        DictionaryConfigFile.configURL(supportDirectory: context.supportDirectory)
    }

    /// The dictionary as Muesli would show it, with a file that cannot be used named as a command error.
    static func snapshot(_ context: CLIContext) throws -> DictionaryConfigSnapshot {
        do {
            return try DictionaryConfigFile.read(configURL(context))
        } catch let error as DictionaryConfigFileError {
            throw cliError(error)
        }
    }

    /// The command error for a failure of the config file. Each message names the file and never
    /// quotes what it holds, because the dictionary can hold names.
    static func cliError(_ error: DictionaryConfigFileError) -> CLIError {
        let message = error.errorDescription ?? "config.json could not be used."
        switch error {
        case .configMissing:
            return .notFound(message, fix: "Pass --support-dir with the folder that holds Muesli's config.json, or open Muesli once so it creates the file.")
        case .notJSONObject, .duplicateKey:
            return .invalidInput(message, fix: "Restore a config-backup file beside config.json, or open Muesli once so it saves the file again.")
        case .storedDictionaryUndecodable:
            return .invalidInput(message, fix: "Restore a config-backup file beside config.json, or correct custom_words by hand. No dictionary write runs until then.")
        case .thresholdOutOfRange:
            return .invalidInput(message, fix: "Pass --threshold with a whole percent from 70 to 95.")
        case .malformedResult:
            return .invalidInput(message, fix: "Nothing was written. Run `muesli-cli dictionary list` to see the words as they are.")
        case .configChanged:
            return .configChanged(message, fix: "Run the command again, so it reads the file as it is now.")
        case .ioFailure:
            return .invalidInput(message, fix: "Check that this user can read and write config.json and its folder.")
        }
    }

    /// The envelope warnings for a dictionary Muesli shows from its built-in default.
    static func warnings(for snapshot: DictionaryConfigSnapshot) -> [String] {
        switch snapshot.state {
        case .stored:
            return []
        case .absentKey:
            return ["config.json has no custom_words, so these are Muesli's built-in default words. The first dictionary write stores them with its change."]
        case .undecodable:
            return ["The custom_words value in config.json cannot be read, so these are Muesli's built-in default words, as the app shows them. Every dictionary write is refused until the value is restored."]
        }
    }

    /// The word with this id, or else the one word whose text has the same key the dictionary
    /// import merges on: case and runs of spaces ignored. Two stored words with that key are
    /// refused with both ids, so the caller picks one instead of the command guessing.
    static func resolve(_ target: String, in words: [CustomWord]) throws -> CustomWord {
        let trimmed = target.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw CLIError.invalidInput("No word or id was given.", fix: "Run `muesli-cli dictionary list` to see the words and their ids.")
        }
        if let id = UUID(uuidString: trimmed), let word = words.first(where: { $0.id == id }) {
            return word
        }
        let key = CustomWordDictionaryCodec.normalizedWordKey(trimmed)
        let matches = words.filter { CustomWordDictionaryCodec.normalizedWordKey($0.word) == key }
        switch matches.count {
        case 1:
            return matches[0]
        case 0:
            throw CLIError.notFound(
                "No dictionary word has the id or text \"\(trimmed)\".",
                fix: "Run `muesli-cli dictionary list` to see every word with its id, or `muesli-cli dictionary list --query <text>` to find a word by its text."
            )
        default:
            let ids = matches.map(\.id.uuidString).joined(separator: ", ")
            throw CLIError.invalidInput("More than one dictionary word is written \"\(trimmed)\": \(ids).", fix: "Pass the id of the word you mean.")
        }
    }
}

// MARK: - 4. LIST AND SHOW
extension DictionaryCLI {
    static let sortNames: [String: DictionarySort] = [
        "newest": .newest, "oldest": .oldest, "az": .alphabetical, "za": .reverseAlphabetical,
    ]
    static let replacementNames: [String: DictionaryReplacementFilter] = ["with": .withReplacement, "plain": .plain]
    static let thresholdNames: [String: DictionaryThresholdFilter] = ["strict": .strict, "standard": .standard, "loose": .loose]

    /// The Dictionary screen's query for the flags of `list`.
    static func query(
        search: String?,
        tag: String?,
        untagged: Bool,
        replacement: String?,
        threshold: String?,
        sort: String?
    ) throws -> DictionaryQuery {
        var query = DictionaryQuery()
        query.search = search ?? ""
        if let sort { query.sort = try choice(sort, from: sortNames, flag: "--sort") }
        if let replacement { query.replacement = try choice(replacement, from: replacementNames, flag: "--replacement") }
        if let threshold { query.threshold = try choice(threshold, from: thresholdNames, flag: "--threshold") }
        if untagged, tag != nil {
            throw CLIError.invalidInput("--tag and --untagged cannot be used together.", fix: "Pass one of them.")
        }
        if untagged { query.tag = .untagged }
        // Spelled as edit stores a tag, so a tag typed with runs of spaces still names it, and a
        // blank one is refused instead of matching no word and dropping the filter.
        if let tag {
            guard let canonical = DictionaryBrowser.canonicalTag(tag, existing: []) else {
                throw CLIError.invalidInput("A tag cannot be blank.", fix: "Pass --tag with letters, or leave it out.")
            }
            query.tag = .tag(canonical)
        }
        return query
    }

    private static func choice<Value>(_ text: String, from names: [String: Value], flag: String) throws -> Value {
        guard let value = names[text.lowercased()] else {
            let known = names.keys.sorted().joined(separator: ", ")
            throw CLIError.invalidInput("\(flag) must be one of: \(known).", fix: "Run `muesli-cli spec` for the dictionary flags.")
        }
        return value
    }

    /// The words the Dictionary screen shows for the query, in its order, at most `limit` of
    /// them. The counts and the tag counts cover every word, as the screen's do.
    static func list(context: CLIContext, query: DictionaryQuery, limit: Int?) throws -> (DictionaryListPayload, [String]) {
        if let limit, limit < 1 {
            throw CLIError.invalidInput("--limit must be 1 or more.", fix: "Pass a value such as --limit 50, or leave it out for every word.")
        }
        let file = try snapshot(context)
        let words = file.words
        let visible = DictionaryBrowser.visible(words, query: query)
        let returned = limit.map { Array(visible.prefix($0)) } ?? visible
        var notes = warnings(for: file)
        if case let .tag(name) = query.tag, query.resolved(against: words).tag == .all {
            notes.append("No word has the tag \"\(name)\", so the tag filter was dropped, as the Dictionary screen drops it.")
        }
        let payload = DictionaryListPayload(
            words: returned.map(DictionaryWordRow.init),
            shown: visible.count,
            total: words.count,
            countLabel: DictionaryBrowser.countLabel(visible: visible.count, total: words.count),
            tagCounts: DictionaryBrowser.tagCounts(in: words).map { DictionaryTagCountRow(tag: $0.tag, count: $0.count) },
            dictionaryState: file.state.rawValue,
            usesBuiltInDefault: file.usesBuiltInDefault
        )
        return (payload, notes)
    }

    static func show(context: CLIContext, target: String) throws -> (DictionaryShowPayload, [String]) {
        let file = try snapshot(context)
        let word: CustomWord
        do {
            word = try resolve(target, in: file.words)
        } catch CLIError.notFound where file.state == .undecodable {
            // The words searched are the built-in default, so a stored word is missing because
            // the file cannot be read, and not_found would say it was never added.
            throw cliError(.storedDictionaryUndecodable)
        }
        let payload = DictionaryShowPayload(
            word: DictionaryWordRow(word),
            dictionaryState: file.state.rawValue,
            usesBuiltInDefault: file.usesBuiltInDefault
        )
        return (payload, warnings(for: file))
    }
}

// MARK: - 5. APPLY
enum DictionaryApplySource {
    case text(String)
    case standardInput
    case meeting(Int64)

    var name: String {
        switch self {
        case .text: return "text"
        case .standardInput: return "stdin"
        case .meeting: return "meeting"
        }
    }
}

extension DictionaryCLI {
    static func applySource(text: String?, stdin: Bool, meeting: Int64?) throws -> DictionaryApplySource {
        let given = [text != nil, stdin, meeting != nil].filter { $0 }.count
        guard given == 1 else {
            throw CLIError.invalidInput(
                "Use exactly one of --text, --stdin or --meeting.",
                fix: "For example: muesli-cli dictionary apply --text \"the words to try\""
            )
        }
        if let text { return .text(text) }
        if let meeting { return .meeting(meeting) }
        return .standardInput
    }

    /// Runs the dictionary over the text line by line, the way the app runs it over a meeting
    /// transcript, with each timestamp and speaker label kept. It writes nothing: not the config
    /// and not the meeting.
    static func apply(
        context: CLIContext,
        source: DictionaryApplySource,
        onlyChanged: Bool,
        standardInput: () -> Data
    ) throws -> (DictionaryApplyPayload, [String]) {
        let file = try snapshot(context)
        let text: String
        let meetingID: Int64?
        switch source {
        case let .text(value):
            text = typedText(value)
            meetingID = nil
        case .standardInput:
            let bytes = standardInput()
            let decoded = String(decoding: bytes, as: UTF8.self)
            // Decoding turns each invalid byte into U+FFFD, which would then be matched and
            // printed as if it were the text, so bytes that do not survive the round trip are refused.
            guard Data(decoded.utf8) == bytes else {
                throw CLIError.invalidInput(
                    "Standard input is not valid UTF-8 text, so it was not read.",
                    fix: "Convert the text to UTF-8 first, for example with iconv -t UTF-8."
                )
            }
            text = typedText(decoded)
            meetingID = nil
        case let .meeting(id):
            text = try meetingTranscript(context: context, id: id)
            meetingID = id
        }
        let report = MeetingTranscriptDictionary.applyReporting(to: text, customWords: file.words)
        let rows = report.replacements.map(DictionaryApplyRow.init)
        let payload = DictionaryApplyPayload(
            source: source.name,
            meetingID: meetingID,
            onlyChanged: onlyChanged,
            lineCount: lineCount(text),
            changedLineCount: report.changedLineCount,
            replacements: onlyChanged ? rows.filter(\.changesText) : rows,
            text: report.text,
            dictionaryState: file.state.rawValue,
            usesBuiltInDefault: file.usesBuiltInDefault
        )
        return (payload, warnings(for: file))
    }

    /// A typed or piped text as its lines are read: one leading byte order mark dropped, so the
    /// timestamp and speaker label of line 1 are found instead of matched as words, and the line
    /// breaks written as LF.
    static func typedText(_ text: String) -> String {
        guard text.unicodeScalars.first == "\u{FEFF}" else { return unixLineBreaks(text) }
        return unixLineBreaks(String(text.unicodeScalars.dropFirst()))
    }

    /// A text with CRLF and CR line breaks written as LF. Swift reads CRLF as one
    /// character, so a split on LF would keep the whole text as line 1 and match each later
    /// speaker label as words. A stored transcript is left as the app reads it.
    static func unixLineBreaks(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    /// The lines of a text as an editor counts them: one newline at the end closes the last line
    /// and starts no other, so `echo x` is one line. The lines are split as the replacements
    /// number them, so a replacement's line stays within the count.
    static func lineCount(_ text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        let pieces = text.split(separator: "\n", omittingEmptySubsequences: false).count
        return text.last == "\n" ? pieces - 1 : pieces
    }

    /// The stored transcript through the store call `meetings get` uses, without the schema
    /// upgrade that command runs first, because the upgrade is a write and apply writes nothing.
    static func meetingTranscript(context: CLIContext, id: Int64) throws -> String {
        try ensureDatabaseAvailable(context, command: "muesli-cli dictionary apply")
        let found: MeetingRecord?
        do {
            found = try context.store.meeting(id: id)
        } catch {
            throw CLIError.databaseError(error.localizedDescription, fix: "Open Muesli once so it upgrades the library, then run the command again.")
        }
        guard let meeting = found else {
            throw CLIError.notFound("No meeting exists with id \(id).", fix: "Run `muesli-cli meetings list` to find a valid ID.")
        }
        return meeting.rawTranscript
    }
}

// MARK: - 6. WRITES
/// What a write needs from the world around it. The live values read the clock, look for a
/// running Muesli, sleep and post the notice the app's relay listens for; a test passes its own.
struct DictionaryWriteEnvironment {
    var now: () -> Date = { Date() }
    var isMuesliRunning: () -> Bool = DictionaryCLI.muesliIsRunning
    var wait: (TimeInterval) -> Void = { Thread.sleep(forTimeInterval: $0) }
    var postNotice: () -> Void = { DictionaryChanges.postAcrossProcesses() }
    var beforeSwap: () -> Void = {}

    static var live: DictionaryWriteEnvironment { DictionaryWriteEnvironment() }
}

struct DictionaryWordEdit: Encodable, Equatable {
    let before: DictionaryWordRow
    let after: DictionaryWordRow
}

struct DictionaryImportSummary: Encodable, Equatable {
    let file: String
    let addedCount: Int
    let updatedCount: Int
    let skippedCount: Int
    let adjustedThresholdCount: Int
}

/// The answer of every dictionary write. `backupPath` is the copy of config.json from before
/// the command, and `verified` is true only when the file was read back holding `after`. A dry
/// run has no backup and no verification, because it writes nothing.
struct DictionaryWritePayload: Encodable {
    let action: String
    let dryRun: Bool
    let changed: Bool
    let written: Bool
    let configPath: String
    let backupPath: String?
    let retryBackupPath: String?
    let muesliRunning: Bool?
    let noticePosted: Bool
    let retried: Bool
    let verified: Bool?
    let added: [DictionaryWordRow]
    let updated: [DictionaryWordEdit]
    let removed: [DictionaryWordRow]
    let before: [DictionaryWordRow]
    let after: [DictionaryWordRow]
    let importSummary: DictionaryImportSummary?
    let dictionaryState: String
    let usesBuiltInDefault: Bool
}

/// One entry of the portable file the Dictionary screen exports, with the same keys and no id.
struct DictionaryPortableRow: Codable, Equatable {
    let word: String
    let replacement: String?
    let matchingThreshold: Double
    let addedAt: String?
    let tags: [String]?

    enum CodingKeys: String, CodingKey {
        case word
        case replacement
        case matchingThreshold = "matching_threshold"
        case addedAt = "added_at"
        case tags
    }
}

struct DictionaryExportPayload: Encodable {
    let count: Int
    let dryRun: Bool
    let outputPath: String?
    let written: Bool
    let words: [DictionaryPortableRow]?
    let dictionaryState: String
    let usesBuiltInDefault: Bool
}

extension DictionaryCLI {
    /// How long a write lets a running Muesli take the notice in before it reads the file again.
    static let settleSeconds: TimeInterval = 1.5

    static func muesliIsRunning() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
        process.arguments = ["-x", "Muesli"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    /// Reads the dictionary, applies `change` and writes the result. The app may save its own copy
    /// over the file at any moment, so after the write the file is read again: at once when Muesli
    /// is closed, after `settleSeconds` when it runs. The check asks whether this change is on
    /// disk, so a word the operator added in the app meanwhile does not count as a miss. A miss
    /// reads the file as the app left it, applies the change to that and writes once more; a
    /// change that no longer applies there answers with its own refusal. A second miss is
    /// `config_overwritten`, a file that cannot be read back is reported as that, and every
    /// failure after the first write says that write happened and names each backup made, so an
    /// edit is either confirmed on disk or reported as lost.
    static func commit(
        context: CLIContext,
        action: String,
        dryRun: Bool,
        environment: DictionaryWriteEnvironment,
        change: ([CustomWord], Date, DictionaryConfigSnapshot.State) throws -> ([CustomWord], DictionaryImportSummary?)
    ) throws -> (DictionaryWritePayload, [String]) {
        let file = try snapshot(context)
        if file.state == .undecodable { throw cliError(.storedDictionaryUndecodable) }
        let now = environment.now()
        let (wanted, summary) = try change(file.words, now, file.state)
        var notes = warnings(for: file)

        func payload(base: [CustomWord], after: [CustomWord], summary: DictionaryImportSummary?, written: Bool, backup: URL?, retryBackup: URL?, running: Bool?, retried: Bool, verified: Bool?) -> DictionaryWritePayload {
            let (added, updated, removed) = differences(from: base, to: after)
            // A confirmed write was read back as a stored list, so the file no longer shows the
            // default; a dry run and an unchanged file are reported as they were read.
            let state = written ? DictionaryConfigSnapshot.State.stored : file.state
            return DictionaryWritePayload(
                action: action,
                dryRun: dryRun,
                changed: after != base,
                written: written,
                configPath: file.url.path,
                backupPath: backup?.path,
                retryBackupPath: retryBackup?.path,
                muesliRunning: running,
                noticePosted: written,
                retried: retried,
                verified: verified,
                added: added,
                updated: updated,
                removed: removed,
                before: base.map(DictionaryWordRow.init),
                after: after.map(DictionaryWordRow.init),
                importSummary: summary,
                dictionaryState: state.rawValue,
                usesBuiltInDefault: state != .stored
            )
        }

        guard wanted != file.words else {
            notes.append("This changes no word, so nothing was written.")
            return (payload(base: file.words, after: wanted, summary: summary, written: false, backup: nil, retryBackup: nil, running: nil, retried: false, verified: nil), notes)
        }
        if dryRun {
            let rendered = try configFileStep { try DictionaryConfigFile.render(wanted, over: file) }
            return (payload(base: file.words, after: rendered.after, summary: summary, written: false, backup: nil, retryBackup: nil, running: nil, retried: false, verified: nil), notes)
        }

        let first = try configFileStep {
            try DictionaryConfigFile.write(wanted, over: file, now: now, beforeSwap: environment.beforeSwap)
        }
        environment.postNotice()
        let running = environment.isMuesliRunning()
        if settle(first, over: file.words, running: running, environment: environment) == .holds {
            return (payload(base: file.words, after: first.after, summary: summary, written: true, backup: first.backupURL, retryBackup: nil, running: running, retried: false, verified: true), storedNotes(over: file))
        }

        // The backups sit beside the file the write replaced, which is the link's target when
        // config.json is a link, so the folder is named rather than assumed.
        let folder = first.backupURL.deletingLastPathComponent().path
        let landed = "This change was written to config.json once and then not found in it when the file was checked. The file from before this command is saved as \(first.backupURL.lastPathComponent) in \(folder)."
        func lost(_ retryBackup: URL) -> CLIError {
            CLIError.configOverwritten(
                "Muesli saved its own copy of the dictionary over this change, so the change is not in config.json. The file from before this command is saved as \(first.backupURL.lastPathComponent), and the file Muesli left before the second write as \(retryBackup.lastPathComponent), in \(folder).",
                fix: "Close Muesli, then run the command again."
            )
        }

        let fresh: DictionaryConfigSnapshot
        do {
            fresh = try DictionaryConfigFile.read(file.url)
        } catch let error as DictionaryConfigFileError {
            throw afterFirstWrite(cliError(error), landed: landed, step: "config.json could not be read back to write the change again")
        }
        guard fresh.state != .undecodable else {
            throw afterFirstWrite(cliError(.storedDictionaryUndecodable), landed: landed, step: "config.json could not be read back to write the change again")
        }
        let again: [CustomWord]
        let againSummary: DictionaryImportSummary?
        let second: DictionaryConfigWrite
        do {
            (again, againSummary) = try change(fresh.words, now, fresh.state)
        } catch let error as CLIError {
            throw afterFirstWrite(error, landed: landed, step: "Applied to the file as it is now, the change was refused")
        }
        // A write that fails at the swap itself has already made its backup and keeps it, and
        // its error does not carry the name, so the backups of the folder are compared.
        let retryFolder = fresh.url.deletingLastPathComponent()
        let backupsBeforeRetry = backupNames(in: retryFolder)
        do {
            second = try configFileStep {
                try DictionaryConfigFile.write(again, over: fresh, now: now, beforeSwap: environment.beforeSwap)
            }
        } catch let error as CLIError {
            var named = landed
            for name in backupNames(in: retryFolder).subtracting(backupsBeforeRetry).sorted() {
                named += " The file Muesli left before the second write is saved as \(name) in \(retryFolder.path)."
            }
            throw afterFirstWrite(error, landed: named, step: "The second write failed")
        }
        environment.postNotice()
        switch settle(second, over: fresh.words, running: running, environment: environment) {
        case .holds:
            break
        case .missing:
            throw lost(second.backupURL)
        case .unreadable:
            let both = "This change was written to config.json twice, and the file could not be read back after the second write. The file from before this command is saved as \(first.backupURL.lastPathComponent), and the file Muesli left before the second write as \(second.backupURL.lastPathComponent), in \(folder)."
            throw afterFirstWrite(unreadableCause(second.configURL), landed: both, step: "config.json could not be read back to check the change")
        }
        var retriedNotes = storedNotes(over: fresh)
        retriedNotes.append("Muesli saved over the first write, so the change was written a second time and then confirmed.")
        return (payload(base: fresh.words, after: second.after, summary: againSummary, written: true, backup: first.backupURL, retryBackup: second.backupURL, running: running, retried: true, verified: true), retriedNotes)
    }

    /// The notes of a confirmed write over `base`. A file without the key showed the built-in
    /// default, and the change was made to that list, which the file now stores.
    private static func storedNotes(over base: DictionaryConfigSnapshot) -> [String] {
        guard base.state == .absentKey else { return [] }
        return ["config.json had no custom_words, so this change was made to Muesli's built-in default words, and the result is now stored in config.json."]
    }

    /// A failure after the first write reached the file, with its own code and fix and a message
    /// that says the write happened and where the backup is, because config.json may then hold
    /// neither the file from before the command nor this change.
    static func afterFirstWrite(_ error: CLIError, landed: String, step: String) -> CLIError {
        let message = "\(landed) \(step): \(error.errorBody.message)"
        switch error {
        case let .invalidInput(_, fix): return .invalidInput(message, fix: fix)
        case let .notFound(_, fix): return .notFound(message, fix: fix)
        case let .databaseUnavailable(_, fix): return .databaseUnavailable(message, fix: fix)
        case let .databaseError(_, fix): return .databaseError(message, fix: fix)
        case let .configChanged(_, fix): return .configChanged(message, fix: fix)
        case let .configOverwritten(_, fix): return .configOverwritten(message, fix: fix)
        }
    }

    /// What the check after a write found: the change, a file without it, or a file whose
    /// dictionary cannot be read at all, which is not evidence that Muesli saved over it.
    private enum Settle {
        case holds
        case missing
        case unreadable
    }

    /// Whether the file carries the write's change once a running app had time to react.
    private static func settle(_ write: DictionaryConfigWrite, over base: [CustomWord], running: Bool, environment: DictionaryWriteEnvironment) -> Settle {
        let found: [CustomWord]?
        if running {
            environment.wait(settleSeconds)
            found = DictionaryConfigFile.readBack(write.configURL)
        } else {
            found = write.readBack
        }
        guard let found else { return .unreadable }
        return holds(write.after, over: base, in: found) ? .holds : .missing
    }

    /// The read's own refusal for a file whose dictionary cannot be read back, so the failure
    /// says why: no file, not a JSON object, or a dictionary value that does not decode. A file
    /// read without a refusal and with a value that decodes, or with no value at all, holds no
    /// broken dictionary to restore by hand, so the cause is the read back itself.
    private static func unreadableCause(_ url: URL) -> CLIError {
        let snapshot: DictionaryConfigSnapshot
        do {
            snapshot = try DictionaryConfigFile.read(url)
        } catch let error as DictionaryConfigFileError {
            return cliError(error)
        } catch {
            return cliError(.ioFailure(error.localizedDescription))
        }
        if snapshot.state == .undecodable { return cliError(.storedDictionaryUndecodable) }
        return cliError(.ioFailure("config.json changed or could not be read for a moment while the change was checked."))
    }

    /// The names of the dictionary backups in a folder.
    private static func backupNames(in folder: URL) -> Set<String> {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return Set(names.filter { $0.hasPrefix("config-backup-") && $0.hasSuffix(".json") })
    }

    /// Whether `found` carries the change from `base` to `wanted`: every word added or edited is
    /// there as written, matched by id, and every word removed is gone. Other words on disk, such
    /// as one the operator added in the app meanwhile, do not count against it.
    static func holds(_ wanted: [CustomWord], over base: [CustomWord], in found: [CustomWord]?) -> Bool {
        guard let found else { return false }
        let onDisk = Dictionary(found.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let before = Dictionary(base.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let kept = Set(wanted.map(\.id))
        for word in wanted where before[word.id] != word {
            guard onDisk[word.id] == word else { return false }
        }
        for word in base where !kept.contains(word.id) {
            guard onDisk[word.id] == nil else { return false }
        }
        return true
    }

    private static func configFileStep<Value>(_ body: () throws -> Value) throws -> Value {
        do {
            return try body()
        } catch let error as DictionaryConfigFileError {
            throw cliError(error)
        }
    }

    /// The words a change added, edited and removed, matched by id in the order of the lists.
    static func differences(from before: [CustomWord], to after: [CustomWord]) -> ([DictionaryWordRow], [DictionaryWordEdit], [DictionaryWordRow]) {
        let old = Dictionary(before.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let new = Set(after.map(\.id))
        var added: [DictionaryWordRow] = []
        var updated: [DictionaryWordEdit] = []
        for word in after {
            if let previous = old[word.id] {
                if previous != word { updated.append(DictionaryWordEdit(before: DictionaryWordRow(previous), after: DictionaryWordRow(word))) }
            } else {
                added.append(DictionaryWordRow(word))
            }
        }
        let removed = before.filter { !new.contains($0.id) }.map(DictionaryWordRow.init)
        return (added, updated, removed)
    }

    /// A typed whole percent as the stored threshold, refused outside 70 to 95 rather than clamped.
    static func threshold(percent: Int?) throws -> Double? {
        guard let percent else { return nil }
        return try configFileStep { try DictionaryConfigFile.threshold(percent: Double(percent)) }
    }

    /// A tag as the dictionary already spells it, so `client` joins an existing `Client`.
    static func canonicalTags(_ tags: [String], existing: [String]) throws -> [String] {
        var known = existing
        var result: [String] = []
        for tag in tags {
            guard let canonical = DictionaryBrowser.canonicalTag(tag, existing: known) else {
                throw CLIError.invalidInput("A tag cannot be blank.", fix: "Pass --tag with letters, or leave it out.")
            }
            known.append(canonical)
            result.append(canonical)
        }
        return CustomWord.normalizedTags(result)
    }

    /// A text as one shell word in single quotes, so a fix can be pasted as it is printed.
    static func shellQuoted(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    /// The Dictionary screen's add for each text: trimmed, a blank replacement stored as none,
    /// dated now. A text whose key an existing word or an earlier text already has is refused,
    /// because an import would merge the two into one entry. `idsAreStored` is false when the
    /// words are the built-in default, whose ids do not outlive this command.
    static func adding(
        _ texts: [String],
        replacement: String?,
        thresholdPercent: Int?,
        tags: [String],
        to words: [CustomWord],
        idsAreStored: Bool = true,
        now: Date
    ) throws -> [CustomWord] {
        guard !texts.isEmpty else {
            throw CLIError.invalidInput("No word was given.", fix: "For example: muesli-cli dictionary add Kubernetes --dry-run")
        }
        let threshold = try threshold(percent: thresholdPercent) ?? 0.85
        let written = replacement?.trimmingCharacters(in: .whitespacesAndNewlines)
        let tagged = try canonicalTags(tags, existing: DictionaryBrowser.tagCounts(in: words).map(\.tag))
        var result = words
        let taken = Dictionary(words.map { (CustomWordDictionaryCodec.normalizedWordKey($0.word), $0) }, uniquingKeysWith: { first, _ in first })
        var given: Set<String> = []
        for text in texts {
            let word = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !word.isEmpty else {
                throw CLIError.invalidInput("A word cannot be blank.", fix: "Pass the word to add, in quotes when it holds spaces.")
            }
            let key = CustomWordDictionaryCodec.normalizedWordKey(word)
            if given.contains(key) {
                throw CLIError.invalidInput(
                    "\"\(word)\" is given twice in this command. Nothing was written.",
                    fix: "Pass each word once."
                )
            }
            given.insert(key)
            if let present = taken[key] {
                // The built-in default gets a new id on every read, so only its text names it
                // for a later command.
                let handle = idsAreStored ? present.id.uuidString : shellQuoted(present.word)
                throw CLIError.invalidInput(
                    "\"\(word)\" is already in the dictionary as \"\(present.word)\" (\(present.id.uuidString)).",
                    fix: "Use `muesli-cli dictionary edit \(handle)` to change it."
                )
            }
            let entry = CustomWord(word: word, replacement: written?.isEmpty == false ? written : nil, matchingThreshold: threshold, addedAt: now, tags: tagged)
            result.append(entry)
        }
        return result
    }

    struct WordEdit {
        var replacement: String?
        var clearReplacement = false
        var thresholdPercent: Int?
        var addTags: [String] = []
        var removeTags: [String] = []
        var rename: String?

        var isEmpty: Bool {
            replacement == nil && !clearReplacement && thresholdPercent == nil && addTags.isEmpty && removeTags.isEmpty && rename == nil
        }
    }

    /// The Dictionary screen's edit for each target, keeping its id and added date. Tags go
    /// through the same edits as the screen's tag menu.
    static func editing(_ targets: [String], with edit: WordEdit, in words: [CustomWord]) throws -> [CustomWord] {
        guard !targets.isEmpty else {
            throw CLIError.invalidInput("No word or id was given.", fix: "Run `muesli-cli dictionary list` to see the words and their ids.")
        }
        guard !edit.isEmpty else {
            throw CLIError.invalidInput(
                "Nothing to change was given.",
                fix: "Pass --replacement, --clear-replacement, --threshold, --add-tag, --remove-tag or --rename."
            )
        }
        if edit.replacement != nil, edit.clearReplacement {
            throw CLIError.invalidInput("--replacement and --clear-replacement cannot be used together.", fix: "Pass one of them.")
        }
        let threshold = try threshold(percent: edit.thresholdPercent)
        var ids: [UUID] = []
        for target in targets {
            let id = try resolve(target, in: words).id
            if !ids.contains(id) { ids.append(id) }
        }
        // Counted after resolving, so a word named by its text and by its id is one word.
        if edit.rename != nil, ids.count > 1 {
            throw CLIError.invalidInput("--rename changes one word, and \(ids.count) were given.", fix: "Pass one word or id with --rename.")
        }
        var result = words
        for id in ids {
            guard let index = result.firstIndex(where: { $0.id == id }) else { continue }
            var word = result[index]
            if let rename = edit.rename {
                let text = rename.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else {
                    throw CLIError.invalidInput("A word cannot be blank.", fix: "Pass the new text with --rename.")
                }
                let key = CustomWordDictionaryCodec.normalizedWordKey(text)
                if let other = result.first(where: { $0.id != id && CustomWordDictionaryCodec.normalizedWordKey($0.word) == key }) {
                    throw CLIError.invalidInput(
                        "\"\(text)\" is already in the dictionary as \"\(other.word)\" (\(other.id.uuidString)).",
                        fix: "Pick another text, or remove that word first."
                    )
                }
                word.word = text
            }
            if let replacement = edit.replacement {
                let text = replacement.trimmingCharacters(in: .whitespacesAndNewlines)
                word.replacement = text.isEmpty ? nil : text
            }
            if edit.clearReplacement { word.replacement = nil }
            if let threshold { word.matchingThreshold = threshold }
            result[index] = word
        }
        let chosen = Set(ids)
        for tag in edit.addTags {
            guard DictionaryBrowser.canonicalTag(tag, existing: []) != nil else {
                throw CLIError.invalidInput("A tag cannot be blank.", fix: "Pass --add-tag with letters.")
            }
            result = DictionaryEdits.adding(tag: tag, to: chosen, in: result)
        }
        // Spelled as --add-tag stores it, so a tag typed with runs of spaces still names it.
        for tag in edit.removeTags {
            guard let canonical = DictionaryBrowser.canonicalTag(tag, existing: []) else {
                throw CLIError.invalidInput("A tag cannot be blank.", fix: "Pass --remove-tag with letters.")
            }
            result = DictionaryEdits.removing(tag: canonical, from: chosen, in: result)
        }
        return result
    }

    static func removing(_ targets: [String], from words: [CustomWord]) throws -> [CustomWord] {
        guard !targets.isEmpty else {
            throw CLIError.invalidInput("No word or id was given.", fix: "Run `muesli-cli dictionary list` to see the words and their ids.")
        }
        let ids = try Set(targets.map { try resolve($0, in: words).id })
        return DictionaryEdits.removing(ids: ids, from: words)
    }

    /// The Dictionary screen's import: either file format, thresholds outside the range counted
    /// and clamped, and the entries merged by the key the screen merges on. The file is read once,
    /// before the first write, so a retry merges the same entries even when the file is the
    /// config.json the app just saved over.
    static func readImport(path: String) throws -> (url: URL, decoded: CustomWordDictionaryCodec.DecodeResult) {
        let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw CLIError.notFound("No file exists at \(url.path).", fix: "Pass the path of a dictionary file exported by Muesli, or of a Muesli config.json.")
        }
        let decoded: CustomWordDictionaryCodec.DecodeResult
        do {
            decoded = try CustomWordDictionaryCodec.decodeReportingAdjustments(Data(contentsOf: url))
        } catch {
            throw CLIError.invalidInput(
                "\(url.lastPathComponent) is not a dictionary file: \(error.localizedDescription)",
                fix: "Pass a JSON array of words, as the Dictionary screen exports it, or a Muesli config.json."
            )
        }
        return (url, decoded)
    }

    static func importing(_ source: (url: URL, decoded: CustomWordDictionaryCodec.DecodeResult), into words: [CustomWord], now: Date) -> ([CustomWord], DictionaryImportSummary) {
        let (url, decoded) = source
        let merged = CustomWordDictionaryCodec.merge(decoded.words, into: words, now: now)
        let summary = DictionaryImportSummary(
            file: url.path,
            addedCount: merged.addedCount,
            updatedCount: merged.updatedCount,
            skippedCount: merged.skippedCount,
            adjustedThresholdCount: decoded.adjustedThresholdCount
        )
        return (merged.words, summary)
    }

    /// The portable file of the Dictionary screen's export. With `output` the bytes go to a new
    /// file, never over an existing one; without it the entries are returned. A stored list that
    /// cannot be read refuses `output`, dry run or not, as it refuses every write, because the
    /// file would hold the built-in default as if it were the dictionary; the returned entries
    /// still carry the default, flagged by the state and the warning.
    /// `beforeMove` runs once the temporary file is complete, so a test can act in that gap, and
    /// `moveExclusively` and `hardLink` stand in for the exclusive move and the hard link, so a
    /// test can play a volume without them.
    static func export(
        context: CLIContext,
        output: String?,
        dryRun: Bool,
        beforeMove: () -> Void = {},
        moveExclusively: (String, String) -> Int32 = DictionaryCLI.renameExclusively,
        hardLink: (String, String) -> Int32 = DictionaryCLI.hardLink
    ) throws -> (DictionaryExportPayload, [String]) {
        let file = try snapshot(context)
        if output != nil, file.state == .undecodable { throw cliError(.storedDictionaryUndecodable) }
        let bytes: Data
        let rows: [DictionaryPortableRow]
        do {
            bytes = try CustomWordDictionaryCodec.encode(file.words)
            rows = try JSONDecoder().decode([DictionaryPortableRow].self, from: bytes)
        } catch {
            throw CLIError.invalidInput("The dictionary could not be encoded: \(error.localizedDescription)", fix: "Run `muesli-cli dictionary list` to see the words as they are.")
        }
        var written = false
        var target: URL?
        if let output {
            let url = URL(fileURLWithPath: (output as NSString).expandingTildeInPath)
            target = url
            // The exclusive move refuses a link that points nowhere, so the link itself counts
            // as taken, in the dry run as in the write.
            var linkInfo = stat()
            guard lstat(url.path, &linkInfo) != 0 else { throw takenTarget(url) }
            // The URL drops a closing slash, so a folder that does not exist yet would be
            // written as a file of that name.
            if output.hasSuffix("/") {
                throw CLIError.invalidInput(
                    "\(url.path)/ names a folder, and export writes a file.",
                    fix: "Pass --output with a file path, such as \(url.appendingPathComponent("dictionary.json").path), in a folder that exists."
                )
            }
            if dryRun {
                // The write would stop at the temporary file in the folder, or at the move to a
                // name longer than the volume allows, so the dry run refuses the same outputs
                // with the same message.
                let code = folderProblem(for: url)
                if code != 0 { throw writeFailure(url, code) }
                if url.lastPathComponent.utf8.count > Int(NAME_MAX) { throw writeFailure(url, ENAMETOOLONG) }
                // PATH_MAX counts the closing NUL, so a path of that many bytes fails the move.
                if url.path.utf8.count >= Int(PATH_MAX) { throw writeFailure(url, ENAMETOOLONG) }
            } else {
                try writeNewFile(bytes, to: url, beforeMove: beforeMove, moveExclusively: moveExclusively, hardLink: hardLink)
                written = true
            }
        }
        let payload = DictionaryExportPayload(
            count: rows.count,
            dryRun: dryRun,
            outputPath: target?.path,
            written: written,
            words: output == nil || dryRun ? rows : nil,
            dictionaryState: file.state.rawValue,
            usesBuiltInDefault: file.usesBuiltInDefault
        )
        return (payload, warnings(for: file))
    }

    /// Writes the bytes to a temporary file in the target's folder and then moves it to the
    /// target only when no file is there, so an interrupted export leaves no partial file at the
    /// path and a file that appeared meanwhile is kept. The temporary file goes on every path.
    /// A volume with neither the exclusive move nor hard links gets the target created only when
    /// nothing is there and the bytes written into it, which still never replaces a file; a write
    /// that fails removes it, and only there can an export killed part way leave a partial file.
    static func writeNewFile(
        _ bytes: Data,
        to url: URL,
        beforeMove: () -> Void,
        moveExclusively: (String, String) -> Int32 = DictionaryCLI.renameExclusively,
        hardLink: (String, String) -> Int32 = DictionaryCLI.hardLink
    ) throws {
        func failure(_ code: Int32) -> CLIError { writeFailure(url, code) }
        // The temporary name has a fixed length, so a target name as long as the volume allows
        // does not make it too long.
        let temporary = url.deletingLastPathComponent().appendingPathComponent(".muesli-export-\(UUID().uuidString).tmp")
        let descriptor = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL, exportFileMode)
        guard descriptor >= 0 else { throw failure(errno) }
        defer { unlink(temporary.path) }
        let code = writeAndClose(descriptor, bytes)
        guard code == 0 else { throw failure(code) }
        beforeMove()
        var moveCode = moveExclusively(temporary.path, url.path)
        // A volume without the exclusive move (SMB, exFAT) answers ENOTSUP. A hard link also
        // refuses a path that is taken, and the deferred unlink then drops the temporary name.
        if moveCode == ENOTSUP {
            moveCode = hardLink(temporary.path, url.path)
            // A volume without hard links (exFAT) answers ENOTSUP or EPERM, as link(2) allows.
            if moveCode == ENOTSUP || moveCode == EPERM {
                moveCode = createExclusively(url.path, bytes)
            }
        }
        guard moveCode == 0 else {
            if moveCode == EEXIST { throw takenTarget(url) }
            throw failure(moveCode)
        }
    }

    /// The refusal of an export file that could not be written, with the system's reason.
    static func writeFailure(_ url: URL, _ code: Int32) -> CLIError {
        CLIError.invalidInput(
            "\(url.lastPathComponent) could not be written: \(String(cString: strerror(code)))",
            fix: "Pass --output with a path in a folder this user can write."
        )
    }

    /// The refusal of an output path that is taken. A folder is named as one, with a file path
    /// inside it, because "a file already exists" would send the operator looking for a file.
    static func takenTarget(_ url: URL) -> CLIError {
        var isFolder: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue {
            return CLIError.invalidInput(
                "\(url.path) is a folder, and export writes a file.",
                fix: "Pass --output with a file path inside it, such as \(url.appendingPathComponent("dictionary.json").path)."
            )
        }
        return CLIError.invalidInput("A file already exists at \(url.path), and export never replaces one.", fix: "Pass --output with a new file path.")
    }

    /// The error number creating a file in the target's folder would meet: a missing folder, a
    /// file where the folder should be, or a folder this user cannot write. 0 when none applies.
    static func folderProblem(for url: URL) -> Int32 {
        let folder = url.deletingLastPathComponent().path
        var info = stat()
        guard stat(folder, &info) == 0 else { return errno }
        guard info.st_mode & S_IFMT == S_IFDIR else { return ENOTDIR }
        return access(folder, W_OK | X_OK) == 0 ? 0 : errno
    }

    /// Moves a file to a path only when nothing is there, answering 0 or the error number.
    static func renameExclusively(_ from: String, _ to: String) -> Int32 {
        renamex_np(from, to, UInt32(RENAME_EXCL)) == 0 ? 0 : errno
    }

    /// The mode an export file is created with, before the umask, on every path.
    static let exportFileMode = mode_t(0o666)

    /// Creates a file at a path only when nothing is there and writes the bytes into it,
    /// answering 0 or the error number. A file that cannot be completed is removed, so no part of
    /// the dictionary is left at the path.
    static func createExclusively(_ path: String, _ bytes: Data) -> Int32 {
        let descriptor = open(path, O_WRONLY | O_CREAT | O_EXCL, exportFileMode)
        guard descriptor >= 0 else { return errno }
        let code = writeAndClose(descriptor, bytes)
        if code != 0 { unlink(path) }
        return code
    }

    /// Writes all the bytes, flushes them to the disk and closes the file, answering 0 or the
    /// first error number. The file is closed on every path.
    private static func writeAndClose(_ descriptor: Int32, _ bytes: Data) -> Int32 {
        var code: Int32 = 0
        bytes.withUnsafeBytes { buffer in
            var offset = 0
            while offset < buffer.count {
                let count = Darwin.write(descriptor, buffer.baseAddress! + offset, buffer.count - offset)
                if count < 0 {
                    if errno == EINTR { continue }
                    code = errno
                    return
                }
                offset += count
            }
        }
        if code == 0, fsync(descriptor) != 0 { code = errno }
        if close(descriptor) != 0, code == 0 { code = errno }
        return code
    }

    /// Links a file at a second path only when nothing is there, answering 0 or the error number.
    static func hardLink(_ from: String, _ to: String) -> Int32 {
        link(from, to) == 0 ? 0 : errno
    }
}

// MARK: - 7. COMMANDS
struct DictionaryCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "dictionary",
        abstract: "Read and change the Muesli dictionary in config.json, and try it on a text or a meeting.",
        subcommands: [
            DictionaryListCommand.self, DictionaryShowCommand.self,
            DictionaryAddCommand.self, DictionaryEditCommand.self, DictionaryRemoveCommand.self,
            DictionaryImportCommand.self, DictionaryExportCommand.self,
            DictionaryApplyCommand.self,
        ]
    )
}

struct DictionaryListCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "list",
        abstract: "List the dictionary words with the Dictionary screen's search, filters and sort. Read-only."
    )
    @OptionGroup var global: GlobalOptions
    @Option(name: .long, help: "Only words whose text or replacement holds these letters, case and accents ignored.") var query: String?
    @Option(name: .long, help: "Only words with this tag, case and runs of spaces ignored. A blank tag is refused.") var tag: String?
    @Flag(name: .long, help: "Only words without a tag.") var untagged = false
    @Option(name: .long, help: "with or plain: only words with a replacement, or only words without one.") var replacement: String?
    @Option(name: .long, help: "strict, standard or loose: a threshold above, at or below 85 percent.") var threshold: String?
    @Option(name: .long, help: "newest, oldest, az or za. Default: newest.") var sort: String?
    @Option(name: .long, help: "Return at most this many words. The counts still cover every matching word.") var limit: Int?

    func output() throws -> (DictionaryListPayload, [String]) {
        let parsed = try DictionaryCLI.query(search: query, tag: tag, untagged: untagged, replacement: replacement, threshold: threshold, sort: sort)
        return try DictionaryCLI.list(context: CLIContext(options: global), query: parsed, limit: limit)
    }

    func run() throws {
        let (payload, warnings) = try output()
        emitSuccess(command: "muesli-cli dictionary list", data: payload, dbPath: CLIContext(options: global).databaseURL, warnings: warnings)
    }
}

struct DictionaryShowCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "show",
        abstract: "Show one dictionary word, found by its id or its text. Read-only."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "The word's id from `dictionary list`, or its text.") var word: String

    func output() throws -> (DictionaryShowPayload, [String]) {
        try DictionaryCLI.show(context: CLIContext(options: global), target: word)
    }

    func run() throws {
        let (payload, warnings) = try output()
        emitSuccess(command: "muesli-cli dictionary show", data: payload, dbPath: CLIContext(options: global).databaseURL, warnings: warnings)
    }
}

struct DictionaryApplyCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "apply",
        abstract: "List what the dictionary would replace in a text or a meeting transcript. Saves nothing."
    )
    @OptionGroup var global: GlobalOptions
    @Option(name: .long, help: "The text to try.") var text: String?
    @Flag(name: .long, help: "Read the text to try from standard input.") var stdin = false
    @Option(name: .long, help: "Try the stored transcript of this meeting.") var meeting: Int64?
    @Flag(name: .long, help: "List only the matches that change the text.") var onlyChanged = false

    func output(standardInput: () -> Data = { FileHandle.standardInput.readDataToEndOfFile() }) throws -> (DictionaryApplyPayload, [String]) {
        let source = try DictionaryCLI.applySource(text: text, stdin: stdin, meeting: meeting)
        return try DictionaryCLI.apply(context: CLIContext(options: global), source: source, onlyChanged: onlyChanged, standardInput: standardInput)
    }

    func run() throws {
        let (payload, warnings) = try output()
        emitSuccess(command: "muesli-cli dictionary apply", data: payload, dbPath: CLIContext(options: global).databaseURL, warnings: warnings)
    }
}

struct DictionaryAddCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "add",
        abstract: "Add one or more words to the dictionary in config.json, with a dated backup. Try --dry-run first."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "The words to add, each in quotes when it holds spaces.") var words: [String] = []
    @Option(name: .long, help: "The text written in place of each word. Leave out to keep the word as heard.") var replacement: String?
    @Option(name: .long, help: "How close a heard word must be, a whole percent from 70 to 95. Default: 85.") var threshold: Int?
    @Option(name: .long, help: "A tag for each added word. Repeat for more tags.") var tag: [String] = []
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func output(environment: DictionaryWriteEnvironment = .live) throws -> (DictionaryWritePayload, [String]) {
        try DictionaryCLI.commit(context: CLIContext(options: global), action: "add", dryRun: dryRun, environment: environment) { current, now, state in
            (try DictionaryCLI.adding(words, replacement: replacement, thresholdPercent: threshold, tags: tag, to: current, idsAreStored: state == .stored, now: now), nil)
        }
    }

    func run() throws {
        let (payload, warnings) = try output()
        emitSuccess(command: "muesli-cli dictionary add", data: payload, dbPath: CLIContext(options: global).databaseURL, warnings: warnings)
    }
}

struct DictionaryEditCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "edit",
        abstract: "Change one or more dictionary words, found by id or text, with a dated backup. Try --dry-run first."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "The ids from `dictionary list`, or the words' text.") var words: [String] = []
    @Option(name: .long, help: "The new replacement text.") var replacement: String?
    @Flag(name: .long, help: "Remove the replacement, so the word is written as heard.") var clearReplacement = false
    @Option(name: .long, help: "The new threshold, a whole percent from 70 to 95.") var threshold: Int?
    @Option(name: .long, help: "Add this tag. Repeat for more tags.") var addTag: [String] = []
    @Option(name: .long, help: "Remove this tag, case and runs of spaces ignored. A blank tag is refused. Repeat for more tags.") var removeTag: [String] = []
    @Option(name: .long, help: "The new text of the word. Takes exactly one word.") var rename: String?
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func output(environment: DictionaryWriteEnvironment = .live) throws -> (DictionaryWritePayload, [String]) {
        let edit = DictionaryCLI.WordEdit(
            replacement: replacement,
            clearReplacement: clearReplacement,
            thresholdPercent: threshold,
            addTags: addTag,
            removeTags: removeTag,
            rename: rename
        )
        return try DictionaryCLI.commit(context: CLIContext(options: global), action: "edit", dryRun: dryRun, environment: environment) { current, _, _ in
            (try DictionaryCLI.editing(words, with: edit, in: current), nil)
        }
    }

    func run() throws {
        let (payload, warnings) = try output()
        emitSuccess(command: "muesli-cli dictionary edit", data: payload, dbPath: CLIContext(options: global).databaseURL, warnings: warnings)
    }
}

struct DictionaryRemoveCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "remove",
        abstract: "Remove one or more dictionary words, found by id or text, with a dated backup. Try --dry-run first."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "The ids from `dictionary list`, or the words' text.") var words: [String] = []
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func output(environment: DictionaryWriteEnvironment = .live) throws -> (DictionaryWritePayload, [String]) {
        try DictionaryCLI.commit(context: CLIContext(options: global), action: "remove", dryRun: dryRun, environment: environment) { current, _, _ in
            (try DictionaryCLI.removing(words, from: current), nil)
        }
    }

    func run() throws {
        let (payload, warnings) = try output()
        emitSuccess(command: "muesli-cli dictionary remove", data: payload, dbPath: CLIContext(options: global).databaseURL, warnings: warnings)
    }
}

struct DictionaryImportCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "import",
        abstract: "Merge a dictionary file into config.json as the Dictionary screen's import does, with a dated backup. Try --dry-run first."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "A JSON array of words as the Dictionary screen exports it, or a Muesli config.json.") var file: String
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func output(environment: DictionaryWriteEnvironment = .live) throws -> (DictionaryWritePayload, [String]) {
        let source = try DictionaryCLI.readImport(path: file)
        return try DictionaryCLI.commit(context: CLIContext(options: global), action: "import", dryRun: dryRun, environment: environment) { current, now, _ in
            let (words, summary) = DictionaryCLI.importing(source, into: current, now: now)
            return (words, summary)
        }
    }

    func run() throws {
        let (payload, warnings) = try output()
        emitSuccess(command: "muesli-cli dictionary import", data: payload, dbPath: CLIContext(options: global).databaseURL, warnings: warnings)
    }
}

struct DictionaryExportCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "export",
        abstract: "Write the dictionary as the Dictionary screen's portable JSON file, or return it. Never changes config.json."
    )
    @OptionGroup var global: GlobalOptions
    @Option(name: .customLong("output"), help: "A new file to write. Without it the words are returned in data.words.") var outputPath: String?
    @Flag(name: .long, help: "Print what would be written and write nothing.") var dryRun = false

    func output() throws -> (DictionaryExportPayload, [String]) {
        try DictionaryCLI.export(context: CLIContext(options: global), output: outputPath, dryRun: dryRun)
    }

    func run() throws {
        let (payload, warnings) = try output()
        emitSuccess(command: "muesli-cli dictionary export", data: payload, dbPath: CLIContext(options: global).databaseURL, warnings: warnings)
    }
}
