// ───────────────────────────────────────────────────────────────
// MODULE: Speakers Review Command
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import ArgumentParser
import Dispatch
import Foundation
import MuesliCore
import MuesliNativeApp

// MARK: - 2. PAYLOADS
struct SpeakerReviewSuggestionRow: Encodable {
    let meetingID: Int64
    let meetingTitle: String
    let label: String
    let route: String
    let state: String
    let personID: String
    let name: String?
    let identifierOnly: Bool
    let score: Float?
    let confidence: String?
}

struct SpeakerReviewRunPayload: Encodable {
    let dryRun: Bool
    let batchID: String?
    let speakerModelCached: Bool
    let candidateCount: Int
    let selectedCount: Int
    /// Sum of the stored durations of the selected meetings, the audio the review would listen to.
    let audioSeconds: Double
    let limit: Int?
    let reviewedMeetings: [Int64]
    let skippedMeetings: [Int64]
    let suggestions: [SpeakerReviewSuggestionRow]
    let cancelled: Bool
    let interrupted: Bool
    let notes: [String]
    let undo: String?
}

struct SpeakerReviewBatchRow: Encodable {
    let batchID: String
    let startedAt: String
    let meetingIDs: [Int64]
    let voicePrints: Int
    let suggested: Int
    let applied: Int
}

struct SpeakerReviewShowPayload: Encodable {
    let batchID: String
    let startedAt: String
    let meetingIDs: [Int64]
    let rows: [SpeakerReviewSuggestionRow]
}

enum SpeakerReviewDecision: String {
    case accept
    case reject
}

struct SpeakerReviewDecisionItem: Encodable {
    let meetingID: Int64
    let label: String
    let personID: String
    let name: String?
    let result: String
}

struct SpeakerReviewDecisionPayload: Encodable {
    let action: String
    let batchID: String
    let dryRun: Bool
    let changed: Int
    let items: [SpeakerReviewDecisionItem]
    let undo: String?
}

struct SpeakerReviewRemovedRejection: Encodable {
    let meetingID: Int64
    let label: String
    let personID: String
    let name: String?
}

struct SpeakerReviewUndoPayload: Encodable {
    let batchID: String
    let dryRun: Bool
    let removedVoicePrints: Int
    let removedAssignments: Int
    let removedRejections: [SpeakerReviewRemovedRejection]
}

// MARK: - 3. ENVIRONMENT
/// What a review needs from outside the store, so a test can stand in a fake speaker model.
struct SpeakerReviewEnvironment: Sendable {
    var modelsCached: Bool
    var diarize: @Sendable (URL) async throws -> SpeakerBackfillDiarization
    var fileExists: @Sendable (URL) -> Bool
    var progress: @Sendable (String) -> Void

    static func live(allowDownload: Bool) -> SpeakerReviewEnvironment {
        SpeakerReviewEnvironment(
            modelsCached: NativeRecordingDiarizer.modelsAreCached(),
            diarize: NativeRecordingDiarizer.makeDiarize(allowDownload: allowDownload),
            fileExists: { FileManager.default.fileExists(atPath: $0.path) },
            progress: { fputs($0 + "\n", stderr) }
        )
    }
}

private struct UncheckedBox<Value>: @unchecked Sendable {
    let value: Value
}

private final class InterruptFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var raised = false
    func raise() { lock.lock(); raised = true; lock.unlock() }
    var isRaised: Bool { lock.lock(); defer { lock.unlock() }; return raised }
}

// MARK: - 4. REVIEW
extension SpeakerCLI {
    private static func isoString(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }

    private static func personName(_ id: String, names: [String: String]) -> (name: String?, identifierOnly: Bool) {
        guard let name = names[id] else { return (nil, false) }
        let identifierOnly = SpeakerNameLayer.isIdentifierNotName(name)
        return (identifierOnly ? nil : name, identifierOnly)
    }

    /// Runs `body` as a task that a SIGINT cancels. The signal is held for the run and restored
    /// after, so a second interrupt after the run behaves as it always did.
    private static func runUntilInterrupted<T: Sendable>(
        _ body: @escaping @Sendable () async throws -> T
    ) async throws -> (value: T, interrupted: Bool) {
        let flag = InterruptFlag()
        let previous = signal(SIGINT, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGINT, queue: .global())
        let task = Task { try await body() }
        source.setEventHandler {
            flag.raise()
            task.cancel()
        }
        source.resume()
        defer {
            source.cancel()
            signal(SIGINT, previous)
        }
        let value = try await task.value
        return (value, flag.isRaised)
    }

    /// Listens again to the kept recordings and stores suggestions. It names nothing. With
    /// `dryRun` it only counts the meetings and the audio.
    static func reviewRun(
        context: CLIContext,
        limit: Int?,
        dryRun: Bool,
        allowDownload: Bool,
        environment: SpeakerReviewEnvironment,
        notify: () -> Void
    ) async throws -> SpeakerReviewRunPayload {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers review run")
        if let limit, limit < 1 {
            throw CLIError.invalidInput("--limit must be 1 or more.", fix: "Pass a value such as --limit 10.")
        }
        let store = context.store
        let settings = SpeakerIdentitySettings.load(supportDirectory: context.supportDirectory)
        guard settings.voiceMemoryEnabled else {
            throw CLIError.invalidInput(
                "Voice memory is off, so a review has nothing to match against.",
                fix: "Turn on Voice memory in Muesli settings, then run the review again."
            )
        }
        let service = SpeakerBackfillService(
            store: store,
            settings: { settings },
            diarize: environment.diarize,
            fileExists: environment.fileExists
        )
        let candidates = try service.candidates()
        let selected = limit.map { Array(candidates.prefix($0)) } ?? candidates
        let audioSeconds = try selected.reduce(0.0) { sum, candidate in
            sum + (try store.meeting(id: candidate.meetingID)?.durationSeconds ?? 0)
        }
        var notes: [String] = []
        if candidates.isEmpty {
            notes.append("No meeting is waiting: a meeting needs a kept recording, a transcript and no stored voice prints.")
        }
        func payload(
            batchID: String? = nil,
            reviewed: [Int64] = [],
            skipped: [Int64] = [],
            suggestions: [SpeakerReviewSuggestionRow] = [],
            cancelled: Bool = false,
            interrupted: Bool = false,
            notes: [String]
        ) -> SpeakerReviewRunPayload {
            SpeakerReviewRunPayload(
                dryRun: dryRun,
                batchID: batchID,
                speakerModelCached: environment.modelsCached,
                candidateCount: candidates.count,
                selectedCount: selected.count,
                audioSeconds: audioSeconds,
                limit: limit,
                reviewedMeetings: reviewed,
                skippedMeetings: skipped,
                suggestions: suggestions,
                cancelled: cancelled,
                interrupted: interrupted,
                notes: notes,
                undo: batchID.map { "muesli-cli speakers review undo \($0)" }
            )
        }
        if dryRun {
            if !environment.modelsCached && !allowDownload {
                notes.append("The speaker model is not on this Mac. A real run needs --allow-download, or open Muesli once so it downloads the model.")
            }
            return payload(notes: notes)
        }
        if selected.isEmpty { return payload(notes: notes) }
        guard environment.modelsCached || allowDownload else {
            throw CLIError.notFound(
                "The speaker model is not on this Mac.",
                fix: "Open Muesli once so it downloads the speaker model, or pass --allow-download to let this command download it. The download carries no meeting content."
            )
        }

        let batchID = UUID().uuidString
        let box = UncheckedBox(value: service)
        let progress = environment.progress
        let outcome: (value: SpeakerBackfillReport, interrupted: Bool)
        do {
            outcome = try await runUntilInterrupted {
                try await box.value.run(selected, batchID: batchID) { index, total in
                    guard index < total else { return }
                    progress("speakers review: meeting \(index + 1) of \(total) (id \(selected[index].meetingID))")
                }
            }
        } catch {
            throw CLIError.databaseError("The review stopped and its rows were removed: \(error.localizedDescription)")
        }
        let report = outcome.value
        if try settleInterruptedRun(interrupted: outcome.interrupted, report: report, batchID: batchID, undo: { try service.undo(batchID: batchID) }) {
            return payload(cancelled: true, interrupted: outcome.interrupted, notes: ["The review was cancelled and every row it wrote was removed."])
        }
        if report.reviewedMeetingIDs.isEmpty {
            notes.append("No meeting could be read. Check that the recordings still exist and that the speaker model loads.")
        }
        let names = try store.personDisplayNames()
        let rows = report.suggestions.map { suggestion -> SpeakerReviewSuggestionRow in
            let person = personName(suggestion.personID, names: names)
            return SpeakerReviewSuggestionRow(
                meetingID: suggestion.meetingID,
                meetingTitle: suggestion.meetingTitle,
                label: suggestion.label,
                route: suggestion.route.rawValue,
                state: "suggested",
                personID: suggestion.personID,
                name: person.name,
                identifierOnly: person.identifierOnly,
                score: suggestion.score,
                confidence: SpeakerRoster.confidence(for: suggestion.score, settings: settings).rawValue
            )
        }
        notify()
        return payload(
            batchID: batchID,
            reviewed: report.reviewedMeetingIDs,
            skipped: report.skippedMeetingIDs,
            suggestions: rows,
            interrupted: outcome.interrupted,
            notes: notes
        )
    }

    /// True when the run ends as cancelled. An interrupt that landed after the service's last check
    /// left its rows in place; the operator asked to stop, so they go now and the exit code 130
    /// always means nothing was kept.
    static func settleInterruptedRun(
        interrupted: Bool,
        report: SpeakerBackfillReport,
        batchID: String,
        undo: () throws -> Void
    ) throws -> Bool {
        if interrupted && !report.cancelled {
            do { try undo() } catch {
                throw CLIError.databaseError(
                    "The review was interrupted but its rows could not be removed: \(error.localizedDescription)",
                    fix: "Run `muesli-cli speakers review undo \(batchID)`."
                )
            }
        }
        return report.cancelled || interrupted
    }

    static func reviewList(context: CLIContext) throws -> [SpeakerReviewBatchRow] {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers review list")
        return try context.store.speakerReviewBatches().map {
            SpeakerReviewBatchRow(
                batchID: $0.batchID,
                startedAt: isoString($0.startedAt),
                meetingIDs: $0.meetingIDs,
                voicePrints: $0.printCount,
                suggested: $0.suggestedCount,
                applied: $0.appliedCount
            )
        }
    }

    private static func batch(_ id: String, store: DictationStore) throws -> SpeakerReviewBatch {
        guard let found = try store.speakerReviewBatches().first(where: { $0.batchID == id }) else {
            throw CLIError.notFound("No review batch has the id \(id).", fix: "Run `muesli-cli speakers review list` to see the batches.")
        }
        return found
    }

    private static func reviewRows(batchID: String, store: DictationStore, settings: SpeakerIdentitySettings) throws -> [SpeakerReviewSuggestionRow] {
        let names = try store.personDisplayNames()
        var titles: [Int64: String] = [:]
        return try store.speakerBatchAssignments(batchID: batchID).map { row in
            if titles[row.meetingID] == nil { titles[row.meetingID] = try store.meeting(id: row.meetingID)?.title ?? "" }
            let person = personName(row.personID, names: names)
            return SpeakerReviewSuggestionRow(
                meetingID: row.meetingID,
                meetingTitle: titles[row.meetingID] ?? "",
                label: row.speakerLabel,
                route: row.route.rawValue,
                state: row.state.rawValue,
                personID: row.personID,
                name: person.name,
                identifierOnly: person.identifierOnly,
                score: row.score,
                confidence: row.score.map { SpeakerRoster.confidence(for: $0, settings: settings).rawValue }
            )
        }
    }

    static func reviewShow(context: CLIContext, batchID: String) throws -> SpeakerReviewShowPayload {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers review show")
        let found = try batch(batchID, store: context.store)
        let settings = SpeakerIdentitySettings.load(supportDirectory: context.supportDirectory)
        return SpeakerReviewShowPayload(
            batchID: found.batchID,
            startedAt: isoString(found.startedAt),
            meetingIDs: found.meetingIDs,
            rows: try reviewRows(batchID: batchID, store: context.store, settings: settings)
        )
    }

    /// Accepts or rejects every suggestion of the batch that nobody decided, one by one, as the
    /// sheet of the app does. A suggestion that changed meanwhile is skipped and named.
    static func reviewDecide(
        context: CLIContext,
        batchID: String,
        decision: SpeakerReviewDecision,
        dryRun: Bool,
        notify: () -> Void
    ) throws -> SpeakerReviewDecisionPayload {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers review \(decision.rawValue)")
        let store = context.store
        _ = try batch(batchID, store: store)
        let settings = SpeakerIdentitySettings.load(supportDirectory: context.supportDirectory)
        let names = try store.personDisplayNames()
        let service = SpeakerAssignmentService(store: store, settings: { settings })
        var items: [SpeakerReviewDecisionItem] = []
        var changed = 0
        for row in try store.speakerBatchAssignments(batchID: batchID) where row.state == .suggested {
            var result = dryRun ? "would \(decision.rawValue)" : decision == .accept ? "accepted" : "rejected"
            if !dryRun {
                do {
                    switch decision {
                    case .accept:
                        try service.accept(meetingID: row.meetingID, route: row.route, label: row.speakerLabel, personID: row.personID)
                    case .reject:
                        try service.reject(meetingID: row.meetingID, route: row.route, label: row.speakerLabel, personID: row.personID)
                    }
                    changed += 1
                } catch is SpeakerAssignmentError {
                    result = "skipped: the suggestion changed"
                }
            }
            items.append(SpeakerReviewDecisionItem(
                meetingID: row.meetingID,
                label: row.speakerLabel,
                personID: row.personID,
                name: personName(row.personID, names: names).name,
                result: result
            ))
        }
        if changed > 0 { notify() }
        return SpeakerReviewDecisionPayload(
            action: decision.rawValue,
            batchID: batchID,
            dryRun: dryRun,
            changed: dryRun ? items.count : changed,
            items: items,
            undo: items.isEmpty ? nil : "muesli-cli speakers review undo \(batchID)"
        )
    }

    /// Removes the batch rows, the names the batch applied and the rejections made on its labels
    /// since it began. A rejection row carries no batch id, so its time stands in for it.
    static func reviewUndo(context: CLIContext, batchID: String, dryRun: Bool, notify: () -> Void) throws -> SpeakerReviewUndoPayload {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers review undo")
        let store = context.store
        let found = try batch(batchID, store: store)
        let names = try store.personDisplayNames()
        let assignments = try store.speakerBatchAssignments(batchID: batchID)
        var removed: [(meetingID: Int64, rejection: SpeakerRejection)] = []
        var rows: [SpeakerReviewRemovedRejection] = []
        for meetingID in found.meetingIDs {
            let labels = Set(try store.speakerVoiceprints(meetingID: meetingID).filter { $0.batchID == batchID }.map(\.speakerLabel))
            for record in try store.speakerRejectionRecords(meetingID: meetingID)
            where labels.contains(record.speakerLabel) && record.createdAt >= found.startedAt {
                removed.append((meetingID, SpeakerRejection(route: record.route, speakerLabel: record.speakerLabel, personID: record.personID)))
                rows.append(SpeakerReviewRemovedRejection(
                    meetingID: meetingID,
                    label: record.speakerLabel,
                    personID: record.personID,
                    name: personName(record.personID, names: names).name
                ))
            }
        }
        if !dryRun {
            try store.deleteSpeakerRows(batchID: batchID, removing: removed)
            notify()
        }
        return SpeakerReviewUndoPayload(
            batchID: batchID,
            dryRun: dryRun,
            removedVoicePrints: found.printCount,
            removedAssignments: assignments.count,
            removedRejections: rows
        )
    }
}

// MARK: - 5. COMMANDS
struct SpeakersReviewCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "review",
        abstract: "Review older meetings: listen again to kept recordings and propose names from stored voices.",
        subcommands: [
            SpeakersReviewRunCommand.self, SpeakersReviewListCommand.self, SpeakersReviewShowCommand.self,
            SpeakersReviewAcceptCommand.self, SpeakersReviewRejectCommand.self, SpeakersReviewUndoCommand.self,
        ]
    )
}

struct SpeakersReviewRunCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "run",
        abstract: "Listen again to kept recordings and store suggestions. Names nothing. Progress goes to stderr; Ctrl-C cancels and removes the rows of the run."
    )
    @OptionGroup var global: GlobalOptions
    @Option(name: .long, help: "Review only the newest N meetings.") var limit: Int?
    @Flag(name: .long, help: "Let this command download the speaker model when it is missing.") var allowDownload = false
    @Flag(name: .long, help: "Count the meetings and the audio and write nothing.") var dryRun = false

    func run() async throws {
        let command = "muesli-cli speakers review run"
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: command)
        let warnings = SpeakerCLI.migrationPolicy(dryRun: dryRun)(context)
        let payload = try await SpeakerCLI.reviewRun(
            context: context,
            limit: limit,
            dryRun: dryRun,
            allowDownload: allowDownload,
            environment: .live(allowDownload: allowDownload),
            notify: { SpeakerNameChanges.postAcrossProcesses() }
        )
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
        if payload.interrupted { Foundation.exit(130) }
    }
}

struct SpeakersReviewListCommand: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "list", abstract: "List the review batches with their meetings and counts. Read-only.")
    @OptionGroup var global: GlobalOptions

    func run() throws {
        let command = "muesli-cli speakers review list"
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: command)
        let (rows, warnings) = try withMigration(context) { try SpeakerCLI.reviewList(context: context) }
        emitSuccess(command: command, data: rows, dbPath: context.databaseURL, warnings: warnings)
    }
}

struct SpeakersReviewShowCommand: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "show", abstract: "Show the suggestions of one review batch. Read-only.")
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Batch id from `speakers review list`.") var batchID: String

    func run() throws {
        let command = "muesli-cli speakers review show"
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: command)
        let (payload, warnings) = try withMigration(context) { try SpeakerCLI.reviewShow(context: context, batchID: batchID) }
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
    }
}

struct SpeakersReviewAcceptCommand: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "accept", abstract: "Accept every undecided suggestion of a review batch.")
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Batch id from `speakers review list`.") var batchID: String
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        let command = "muesli-cli speakers review accept"
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: command)
        let (payload, warnings) = try withMigration(context, migrate: SpeakerCLI.migrationPolicy(dryRun: dryRun)) {
            try SpeakerCLI.reviewDecide(context: context, batchID: batchID, decision: .accept, dryRun: dryRun, notify: { SpeakerNameChanges.postAcrossProcesses() })
        }
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
    }
}

struct SpeakersReviewRejectCommand: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "reject", abstract: "Reject every undecided suggestion of a review batch.")
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Batch id from `speakers review list`.") var batchID: String
    @Flag(name: .long, help: "Print what would change and write nothing.") var dryRun = false

    func run() throws {
        let command = "muesli-cli speakers review reject"
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: command)
        let (payload, warnings) = try withMigration(context, migrate: SpeakerCLI.migrationPolicy(dryRun: dryRun)) {
            try SpeakerCLI.reviewDecide(context: context, batchID: batchID, decision: .reject, dryRun: dryRun, notify: { SpeakerNameChanges.postAcrossProcesses() })
        }
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
    }
}

struct SpeakersReviewUndoCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "undo",
        abstract: "Undo a review: remove its batch rows, the names it applied and the rejections made on its labels since it began. This undo has no undo."
    )
    @OptionGroup var global: GlobalOptions
    @Argument(help: "Batch id from `speakers review list`.") var batchID: String
    @Flag(name: .long, help: "Print what would be removed and write nothing.") var dryRun = false

    func run() throws {
        let command = "muesli-cli speakers review undo"
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: command)
        let (payload, warnings) = try withMigration(context, migrate: SpeakerCLI.migrationPolicy(dryRun: dryRun)) {
            try SpeakerCLI.reviewUndo(context: context, batchID: batchID, dryRun: dryRun, notify: { SpeakerNameChanges.postAcrossProcesses() })
        }
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
    }
}
