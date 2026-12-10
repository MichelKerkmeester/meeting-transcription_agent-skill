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
    /// Why the run offers no undo, nil when `undo` is printed.
    let undoNote: String?

    private enum CodingKeys: String, CodingKey {
        case dryRun, batchID, speakerModelCached, candidateCount, selectedCount, audioSeconds, limit
        case reviewedMeetings, skippedMeetings, suggestions, cancelled, interrupted, notes, undo, undoNote
    }

    /// `batchID`, `undo` and `undoNote` print as null rather than going missing, so an agent reads the
    /// absence of a batch or an undo as a fact.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(dryRun, forKey: .dryRun)
        try container.encode(batchID, forKey: .batchID)
        try container.encode(speakerModelCached, forKey: .speakerModelCached)
        try container.encode(candidateCount, forKey: .candidateCount)
        try container.encode(selectedCount, forKey: .selectedCount)
        try container.encode(audioSeconds, forKey: .audioSeconds)
        try container.encodeIfPresent(limit, forKey: .limit)
        try container.encode(reviewedMeetings, forKey: .reviewedMeetings)
        try container.encode(skippedMeetings, forKey: .skippedMeetings)
        try container.encode(suggestions, forKey: .suggestions)
        try container.encode(cancelled, forKey: .cancelled)
        try container.encode(interrupted, forKey: .interrupted)
        try container.encode(notes, forKey: .notes)
        try container.encode(undo, forKey: .undo)
        try container.encode(undoNote, forKey: .undoNote)
    }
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
    /// Why the decision offers no undo, nil when `undo` is printed.
    let undoNote: String?

    private enum CodingKeys: String, CodingKey {
        case action, batchID, dryRun, changed, items, undo, undoNote
    }

    /// `undo` and `undoNote` print as null rather than going missing, so an agent reads the absence of
    /// an undo as a fact.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(action, forKey: .action)
        try container.encode(batchID, forKey: .batchID)
        try container.encode(dryRun, forKey: .dryRun)
        try container.encode(changed, forKey: .changed)
        try container.encode(items, forKey: .items)
        try container.encode(undo, forKey: .undo)
        try container.encode(undoNote, forKey: .undoNote)
    }
}

/// Why a review payload offers no undo. Each is one plain sentence.
enum SpeakerReviewUndoNote {
    static let dryRun = "A dry run writes nothing, so there is nothing to undo."
    static let nothingChanged = "Nothing changed, so there is nothing to undo."
    static let nothingStored = "The review kept no row, so there is nothing to undo."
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

/// Watches for Ctrl-C from the moment it exists. It is registered with the kernel before `init`
/// returns, and the kernel reports a signal to it even while SIGINT is ignored, so a caller can
/// ignore SIGINT right after making it and still lose no interrupt.
final class SpeakerReviewInterrupts: @unchecked Sendable {
    private let lock = NSLock()
    private var raised = false
    private var onRaise: (@Sendable () -> Void)?
    private let source: DispatchSourceSignal

    init() {
        source = DispatchSource.makeSignalSource(signal: SIGINT, queue: .global())
        let registered = DispatchSemaphore(value: 0)
        source.setRegistrationHandler { registered.signal() }
        source.setEventHandler { [weak self] in self?.raise() }
        source.resume()
        _ = registered.wait(timeout: .now() + 10)
    }

    var isRaised: Bool { lock.lock(); defer { lock.unlock() }; return raised }

    /// Runs `action` on the next interrupt, or at once when one already arrived.
    func whenRaised(_ action: @escaping @Sendable () -> Void) {
        lock.lock()
        onRaise = action
        let already = raised
        lock.unlock()
        if already { action() }
    }

    func stop() { source.cancel() }

    private func raise() {
        lock.lock()
        raised = true
        let action = onRaise
        lock.unlock()
        action?()
    }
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

    /// Runs `body` as a task that an interrupt the watcher sees cancels.
    private static func runUntilInterrupted<T: Sendable>(
        _ interrupts: SpeakerReviewInterrupts,
        _ body: @escaping @Sendable () async throws -> T
    ) async throws -> (value: T, interrupted: Bool) {
        let task = Task { try await body() }
        interrupts.whenRaised { task.cancel() }
        let value = try await task.value
        return (value, interrupts.isRaised)
    }

    /// The run command prints its result after the review and then exits. Ignoring SIGINT for the
    /// rest of the process keeps a Ctrl-C in that gap from killing it with the rows kept and no
    /// batch id printed. The review still sees the signal through its watcher, which the command
    /// makes before it calls this.
    static func ignoreInterruptsUntilExit() {
        _ = signal(SIGINT, SIG_IGN)
    }

    /// 130 tells the shell the run was interrupted, and then nothing was kept.
    static func reviewExitStatus(for payload: SpeakerReviewRunPayload) -> Int32 {
        payload.interrupted ? 130 : 0
    }

    /// Listens again to the kept recordings and stores suggestions. It names nothing. With
    /// `dryRun` it only counts the meetings and the audio. A caller that watches for interrupts from
    /// its own start passes `interrupts`, so a Ctrl-C sent before the review began still cancels it;
    /// without one the run watches for itself and restores SIGINT after.
    static func reviewRun(
        context: CLIContext,
        limit: Int?,
        dryRun: Bool,
        allowDownload: Bool,
        environment: SpeakerReviewEnvironment,
        notify: () -> Void,
        interrupts: SpeakerReviewInterrupts? = nil,
        migrationWarnings: [String] = []
    ) async throws -> SpeakerReviewRunPayload {
        // A wrong call is refused before the store is looked at, so a missing store cannot hide it.
        try validateReviewLimit(limit)
        // A raw store failure after a failed schema upgrade names that upgrade, as the other review commands do.
        return try await mapStoreErrorsAsync(fixFor: { migrationWarnings.first ?? (dryRun ? dryRunFix(for: $0) : nil) }) {
            try ensureDatabaseAvailable(context, command: "muesli-cli speakers review run")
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
            // Only a meeting the run would read is listened to, so only its audio counts. The run's
            // own check decides it, so a dry run cannot count a meeting the run skips.
            let audioSeconds = try selected.reduce(0.0) { sum, candidate in
                sum + (try service.readable(candidate)?.meeting.durationSeconds ?? 0)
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
                    undo: batchID.map { "muesli-cli speakers review undo \($0)\(context.storeArguments)" },
                    undoNote: batchID != nil ? nil : dryRun ? SpeakerReviewUndoNote.dryRun : SpeakerReviewUndoNote.nothingStored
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

            let ownsWatcher = interrupts == nil
            let watcher = interrupts ?? SpeakerReviewInterrupts()
            let previous = ownsWatcher ? signal(SIGINT, SIG_IGN) : nil
            defer {
                if ownsWatcher {
                    watcher.stop()
                    signal(SIGINT, previous)
                }
            }
            // An interrupt that came before any write ends the run here, with nothing to remove.
            if watcher.isRaised {
                return payload(cancelled: true, interrupted: true, notes: ["The review was cancelled before it wrote anything."])
            }

            let batchID = SpeakerBackfillService.newReviewBatchID()
            let box = UncheckedBox(value: service)
            let progress = environment.progress
            let outcome: (value: SpeakerBackfillReport, interrupted: Bool)
            do {
                outcome = try await runUntilInterrupted(watcher) {
                    try await box.value.run(selected, batchID: batchID) { index, total in
                        guard index < total else { return }
                        progress("speakers review: meeting \(index + 1) of \(total) (id \(selected[index].meetingID))")
                    }
                }
            } catch {
                // The service removes its rows once before it rethrows, and that removal can fail too,
                // so what is left is read again rather than assumed. Rows stored before the failure, kept
                // or removed since, may have been read by an app window, so the app is told to read again;
                // a run that failed before storing anything only costs the app a reload.
                notify()
                let remain = reviewRowsRemain(batchID: batchID, store: store)
                // The operator stopped the run and nothing was kept, whatever failed in its cleanup on the
                // way, so it ends as cancelled and exit 130 keeps meaning exactly that.
                if watcher.isRaised, remain == false {
                    return payload(cancelled: true, interrupted: true, notes: ["The review was cancelled and every row it wrote was removed."])
                }
                let undoFix = "Run `muesli-cli speakers review undo \(batchID)\(context.storeArguments)`."
                switch remain {
                case .some(false):
                    throw CLIError.databaseError("The review stopped on a store failure and left no row behind: \(error.localizedDescription)")
                case .some(true):
                    throw CLIError.databaseError(
                        "The review stopped on a store failure and its rows could not be removed: \(error.localizedDescription)",
                        fix: undoFix
                    )
                case .none:
                    // The check could not read the store either, so the message claims neither outcome;
                    // the undo is still named because it reports when no batch is left.
                    throw CLIError.databaseError(
                        "The review stopped on a store failure and whether its rows were removed could not be checked: \(error.localizedDescription)",
                        fix: undoFix
                    )
                }
            }
            let report = outcome.value
            if try settleInterruptedRun(
                interrupted: outcome.interrupted,
                report: report,
                batchID: batchID,
                storeArguments: context.storeArguments,
                undo: { try service.undo(batchID: batchID) },
                notify: notify
            ) {
                // The work had begun, so the run may have stored rows that an app window read while it
                // went on. They are gone now, so the app is told to read again. A notice for a run that
                // stored nothing only costs a reload.
                notify()
                return payload(cancelled: true, interrupted: outcome.interrupted, notes: ["The review was cancelled and every row it wrote was removed."])
            }
            if report.reviewedMeetingIDs.isEmpty {
                notes.append("No meeting could be read. Check that the recordings still exist and that the speaker model loads.")
            }
            // A run that stored no row has nothing to undo, and its undo would fail as not found. It
            // changed nothing the app shows either, so the app is told only when a row was kept. The
            // app is told before any later read, and a read that fails after the rows were kept names
            // the batch, so the rows can still be seen and undone.
            func keptRowsError(_ error: Error) -> CLIError {
                CLIError.databaseError(
                    "The review stored its suggestions but could not read them back: \(error.localizedDescription)",
                    fix: "Run `muesli-cli speakers review show \(batchID)\(context.storeArguments)` to see them, "
                        + "or `muesli-cli speakers review undo \(batchID)\(context.storeArguments)` to remove them."
                )
            }
            let stored: Bool
            do {
                stored = try store.speakerReviewBatches().contains { $0.batchID == batchID }
            } catch {
                notify()
                throw keptRowsError(error)
            }
            if stored { notify() }
            let names: [String: String]
            do {
                names = try store.personDisplayNames()
            } catch {
                guard stored else { throw error }
                throw keptRowsError(error)
            }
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
            return payload(
                batchID: stored ? batchID : nil,
                reviewed: report.reviewedMeetingIDs,
                skipped: report.skippedMeetingIDs,
                suggestions: rows,
                interrupted: outcome.interrupted,
                notes: notes
            )
        }
    }

    /// Whether any row of the batch is still stored, nil when the store cannot tell.
    private static func reviewRowsRemain(batchID: String, store: DictationStore) -> Bool? {
        do {
            if try store.speakerReviewBatches().contains(where: { $0.batchID == batchID }) { return true }
            return try !store.speakerBatchAssignments(batchID: batchID).isEmpty
        } catch {
            return nil
        }
    }

    static func validateReviewLimit(_ limit: Int?) throws {
        if let limit, limit < 1 {
            throw CLIError.invalidInput("--limit must be 1 or more.", fix: "Pass a value such as --limit 10.")
        }
    }

    /// True when the run ends as cancelled. An interrupt that landed after the service's last check
    /// left its rows in place; the operator asked to stop, so they go now and the exit code 130
    /// always means nothing was kept. When they cannot go they stay, and an app window may have read
    /// them, so the app is told before the error leaves.
    static func settleInterruptedRun(
        interrupted: Bool,
        report: SpeakerBackfillReport,
        batchID: String,
        storeArguments: String = "",
        undo: () throws -> Void,
        notify: () -> Void
    ) throws -> Bool {
        if interrupted && !report.cancelled {
            do { try undo() } catch {
                notify()
                throw CLIError.databaseError(
                    "The review was interrupted but its rows could not be removed: \(error.localizedDescription)",
                    fix: "Run `muesli-cli speakers review undo \(batchID)\(storeArguments)`."
                )
            }
        }
        return report.cancelled || interrupted
    }

    /// Maps a store failure outside the schema upgrade, so a raw failure after a failed upgrade still
    /// names that upgrade as its fix. Mapped inside, it would arrive as a finished refusal and lose it.
    /// A dry run skips the upgrade, so its failure on a missing table or column says so.
    static func withReviewStore<T>(
        _ context: CLIContext,
        dryRun: Bool = false,
        migrate: ((CLIContext) -> [String])? = nil,
        _ body: () throws -> T
    ) throws -> (T, [String]) {
        try mapStoreErrors(fixFor: { dryRun ? dryRunFix(for: $0) : nil }) {
            try withMigration(context, migrate: migrate ?? migrationPolicy(dryRun: dryRun), body)
        }
    }

    /// A store failure here stays raw; the command maps it through `withReviewStore`.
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
        notify: () -> Void,
        beforeDecision: () -> Void = {}
    ) throws -> SpeakerReviewDecisionPayload {
        try ensureDatabaseAvailable(context, command: "muesli-cli speakers review \(decision.rawValue)")
        let store = context.store
        _ = try batch(batchID, store: store)
        let settings = SpeakerIdentitySettings.load(supportDirectory: context.supportDirectory)
        let names = try store.personDisplayNames()
        let service = SpeakerAssignmentService(store: store, settings: { settings })
        var items: [SpeakerReviewDecisionItem] = []
        var changed = 0
        // The app hears of every row that landed, also when a later row fails and ends the command.
        defer { if changed > 0 { notify() } }
        do {
            for row in try store.speakerBatchAssignments(batchID: batchID) where row.state == .suggested {
                var result = dryRun ? "would \(decision.rawValue)" : decision == .accept ? "accepted" : "rejected"
                if !dryRun {
                    // The name the label holds now, with its source and lock, checked again inside the
                    // write, so a name the app applied or confirmed after this read is neither replaced
                    // nor deleted.
                    let applied = try store.speakerAssignments(meetingID: row.meetingID)
                        .filter { $0.speakerLabel == row.speakerLabel && $0.state == .applied }
                        .min { $0.route.rawValue < $1.route.rawValue }
                    let expectation = SpeakerNameExpectation(
                        appliedPersonID: applied?.personID,
                        appliedSource: applied?.source,
                        appliedLocked: applied?.locked
                    )
                    beforeDecision()
                    do {
                        switch decision {
                        case .accept:
                            // The person already held the label, so nothing was written to count or undo.
                            if try service.accept(meetingID: row.meetingID, route: row.route, label: row.speakerLabel, personID: row.personID, expecting: expectation) {
                                changed += 1
                            } else {
                                result = "skipped: already named"
                            }
                        case .reject:
                            // The suggestion is read again inside the write, so a name the app accepted, or a
                            // rejection it made, after the batch was read is kept and not counted here.
                            try service.reject(
                                meetingID: row.meetingID,
                                route: row.route,
                                label: row.speakerLabel,
                                personID: row.personID,
                                expecting: expectation,
                                requiringSuggestion: true
                            )
                            changed += 1
                        }
                    } catch SpeakerAssignmentError.changedMeanwhile {
                        result = "skipped: the label was named meanwhile"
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
        } catch let error as CLIError {
            throw error
        } catch {
            // The rows already decided stay decided, so the failure says how many and where to look.
            guard changed > 0 else { throw error }
            let done = decision == .accept ? "accepted" : "rejected"
            throw CLIError.databaseError(
                "\(changed) suggestion\(changed == 1 ? " was" : "s were") \(done) before a store failure stopped the rest: \(error.localizedDescription)",
                fix: "Run `muesli-cli speakers review show \(batchID)\(context.storeArguments)` to see what is left, "
                    + "or `muesli-cli speakers review undo \(batchID)\(context.storeArguments)` to remove the whole review."
            )
        }
        // Undo removes the whole review, so a run that decided nothing offers none.
        let offersUndo = !dryRun && changed > 0
        return SpeakerReviewDecisionPayload(
            action: decision.rawValue,
            batchID: batchID,
            dryRun: dryRun,
            changed: dryRun ? items.count : changed,
            items: items,
            undo: offersUndo ? "muesli-cli speakers review undo \(batchID)\(context.storeArguments)" : nil,
            undoNote: offersUndo ? nil : dryRun ? SpeakerReviewUndoNote.dryRun : SpeakerReviewUndoNote.nothingChanged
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
        try SpeakerCLI.validateReviewLimit(limit)
        // The watcher exists before SIGINT is ignored, so a Ctrl-C from here on cancels the review
        // rather than being dropped by the ignore.
        let interrupts = SpeakerReviewInterrupts()
        defer { interrupts.stop() }
        SpeakerCLI.ignoreInterruptsUntilExit()
        // A dry run opens the store read-only, so it cannot write even the journal mode.
        let context = CLIContext(options: global, readOnly: dryRun)
        try ensureDatabaseAvailable(context, command: command)
        let warnings = SpeakerCLI.migrationPolicy(dryRun: dryRun)(context)
        let payload = try await SpeakerCLI.reviewRun(
            context: context,
            limit: limit,
            dryRun: dryRun,
            allowDownload: allowDownload,
            environment: .live(allowDownload: allowDownload),
            notify: { SpeakerNameChanges.postAcrossProcesses() },
            interrupts: interrupts,
            migrationWarnings: warnings
        )
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
        let status = SpeakerCLI.reviewExitStatus(for: payload)
        if status != 0 { Foundation.exit(status) }
    }
}

struct SpeakersReviewListCommand: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "list", abstract: "List the review batches with their meetings and counts. Read-only.")
    @OptionGroup var global: GlobalOptions

    func run() throws {
        let command = "muesli-cli speakers review list"
        let context = CLIContext(options: global)
        try ensureDatabaseAvailable(context, command: command)
        let (rows, warnings) = try SpeakerCLI.withReviewStore(context) { try SpeakerCLI.reviewList(context: context) }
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
        let (payload, warnings) = try SpeakerCLI.withReviewStore(context) { try SpeakerCLI.reviewShow(context: context, batchID: batchID) }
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
        // A dry run opens the store read-only, so it cannot write even the journal mode.
        let context = CLIContext(options: global, readOnly: dryRun)
        try ensureDatabaseAvailable(context, command: command)
        let (payload, warnings) = try SpeakerCLI.withReviewStore(context, dryRun: dryRun) {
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
        // A dry run opens the store read-only, so it cannot write even the journal mode.
        let context = CLIContext(options: global, readOnly: dryRun)
        try ensureDatabaseAvailable(context, command: command)
        let (payload, warnings) = try SpeakerCLI.withReviewStore(context, dryRun: dryRun) {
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
        // A dry run opens the store read-only, so it cannot write even the journal mode.
        let context = CLIContext(options: global, readOnly: dryRun)
        try ensureDatabaseAvailable(context, command: command)
        let (payload, warnings) = try SpeakerCLI.withReviewStore(context, dryRun: dryRun) {
            try SpeakerCLI.reviewUndo(context: context, batchID: batchID, dryRun: dryRun, notify: { SpeakerNameChanges.postAcrossProcesses() })
        }
        emitSuccess(command: command, data: payload, dbPath: context.databaseURL, warnings: warnings)
    }
}
