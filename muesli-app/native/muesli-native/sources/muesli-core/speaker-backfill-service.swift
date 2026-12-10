// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Backfill Service
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation
import MuesliCore

// MARK: - 2. CANDIDATE
/// One saved meeting whose kept recording the review can diarize again.
public struct SpeakerBackfillCandidate: Sendable, Equatable, Identifiable {
    public let meetingID: Int64
    public let title: String
    public let recordingURL: URL

    public var id: Int64 { meetingID }

    public init(meetingID: Int64, title: String, recordingURL: URL) {
        self.meetingID = meetingID
        self.title = title
        self.recordingURL = recordingURL
    }
}

// MARK: - 3. SUGGESTION
/// One name the review proposes for one transcript label.
public struct SpeakerBackfillSuggestion: Sendable, Equatable, Identifiable {
    public let meetingID: Int64
    public let meetingTitle: String
    public let route: SpeakerAudioRoute
    public let label: String
    public let personID: String
    public let displayName: String
    public let score: Float

    public var id: String { "\(meetingID)|\(label)" }

    public init(
        meetingID: Int64,
        meetingTitle: String,
        route: SpeakerAudioRoute,
        label: String,
        personID: String,
        displayName: String,
        score: Float
    ) {
        self.meetingID = meetingID
        self.meetingTitle = meetingTitle
        self.route = route
        self.label = label
        self.personID = personID
        self.displayName = displayName
        self.score = score
    }
}

// MARK: - 4. REPORT
/// What one run wrote, which meetings it could not read, and whether it stopped
/// early. Every row it wrote shares the batch id, so the run is undone as a whole.
public struct SpeakerBackfillReport: Sendable, Equatable {
    public let batchID: String
    public var suggestions: [SpeakerBackfillSuggestion]
    public var reviewedMeetingIDs: [Int64]
    public var skippedMeetingIDs: [Int64]
    public var cancelled: Bool

    public init(
        batchID: String,
        suggestions: [SpeakerBackfillSuggestion],
        reviewedMeetingIDs: [Int64],
        skippedMeetingIDs: [Int64],
        cancelled: Bool
    ) {
        self.batchID = batchID
        self.suggestions = suggestions
        self.reviewedMeetingIDs = reviewedMeetingIDs
        self.skippedMeetingIDs = skippedMeetingIDs
        self.cancelled = cancelled
    }
}

// MARK: - 5. DIARIZATION
/// The result of diarizing one kept recording: its speaker segments and one voice
/// print per raw speaker id.
public typealias SpeakerBackfillDiarization = (
    segments: [(speakerID: String, start: Double, end: Double)],
    prints: [String: SpeakerPrint]
)

// MARK: - 6. SERVICE
/// Re-diarizes the kept recording of finished meetings, stores the voice print
/// that run yields for each transcript label and proposes a name for the labels
/// no one has named yet.
///
/// The pass exists because a meeting saved before voice memory was on has no
/// print, and its labels therefore can never be named. It only proposes: nothing
/// it writes renames a transcript until the operator accepts it.
public final class SpeakerBackfillService {
    public static let minimumShare = 0.6
    public static let minimumSeconds = 3.0

    /// An audio import also stores its prints on the mixed route under a batch id, so the route
    /// cannot tell a review from an import. A review's batch id starts with this prefix.
    public static let reviewBatchPrefix = "review-"

    /// A fresh batch id that marks its rows as one review.
    public static func newReviewBatchID() -> String {
        reviewBatchPrefix + UUID().uuidString
    }

    private let store: DictationStore
    private let settings: () -> SpeakerIdentitySettings
    private let diarize: @Sendable (URL) async throws -> SpeakerBackfillDiarization
    private let fileExists: (URL) -> Bool

    public init(
        store: DictationStore,
        settings: @escaping () -> SpeakerIdentitySettings,
        diarize: @escaping @Sendable (URL) async throws -> SpeakerBackfillDiarization,
        fileExists: @escaping (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) {
        self.store = store
        self.settings = settings
        self.diarize = diarize
        self.fileExists = fileExists
    }

    // MARK: - 7. CANDIDATES

    /// Meetings the review can offer: finished, saved with a recording and a
    /// transcript, and never diarized before, so a second pass cannot duplicate
    /// the evidence of a first one. Whether the recording still exists is checked
    /// only when it is read.
    public func candidates() throws -> [SpeakerBackfillCandidate] {
        var result: [SpeakerBackfillCandidate] = []
        for meeting in try store.recentMeetings() {
            guard meeting.status == .completed else { continue }
            guard let path = meeting.savedRecordingPath?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !path.isEmpty else { continue }
            guard !meeting.rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                continue
            }
            guard try store.speakerVoiceprints(meetingID: meeting.id).isEmpty else { continue }
            result.append(
                SpeakerBackfillCandidate(
                    meetingID: meeting.id,
                    title: meeting.title,
                    recordingURL: URL(fileURLWithPath: path)
                )
            )
        }
        return result
    }

    // MARK: - 8. TRANSCRIPT LINES

    /// Label and start time of every transcript line that carries a time stamp,
    /// in transcript order. Reserved labels stay, because the alignment uses them
    /// to close the span of the line before them.
    public static func labelLines(
        transcript: String,
        timelineStart: Date,
        timeZone: TimeZone = .current
    ) -> [(label: String, start: Double)] {
        let offset = secondsOfDay(timelineStart, in: timeZone)
        var lines: [(label: String, start: Double)] = []
        // Swift reads "\r\n" as one character, so a character split would read such a
        // transcript as one line.
        for rawLine in transcript.components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: CharacterSet(charactersIn: "\r "))
            guard let stamped = stampedLine(line), let colon = stamped.rest.firstIndex(of: ":") else {
                continue
            }
            // A stamp counts from the timeline start, and a stamp earlier than
            // that start belongs to the day before, so the difference wraps.
            let start = Double((stamped.seconds - offset + 86_400) % 86_400)
            let label = stamped.rest[stamped.rest.startIndex..<colon].trimmingCharacters(in: .whitespaces)
            lines.append((label: label, start: start))
        }
        return lines
    }

    /// The seconds of day of a "[HH:mm:ss] " prefix, with the text after it.
    private static func stampedLine(_ line: String) -> (seconds: Int, rest: Substring)? {
        guard line.hasPrefix("["), line.count >= 9 else { return nil }
        let clockStart = line.index(after: line.startIndex)
        let clockEnd = line.index(clockStart, offsetBy: 8)
        guard line[clockEnd...].hasPrefix("] ") else { return nil }
        guard let seconds = clockSeconds(line[clockStart..<clockEnd]) else { return nil }
        return (seconds, line[line.index(clockEnd, offsetBy: 2)...])
    }

    /// Seconds since midnight of a fixed "HH:mm:ss" text; nil when a position
    /// holds anything other than a digit or a colon.
    private static func clockSeconds(_ clock: Substring) -> Int? {
        let characters = Array(clock)
        guard characters.count == 8, characters[2] == ":", characters[5] == ":" else { return nil }
        var digits: [Int] = []
        for character in characters where character != ":" {
            guard character.isASCII, let digit = character.wholeNumberValue else { return nil }
            digits.append(digit)
        }
        guard digits.count == 6 else { return nil }
        let value = digits.reduce(0) { $0 * 10 + $1 }
        return (value / 10_000) * 3_600 + (value / 100 % 100) * 60 + value % 100
    }

    // MARK: - 9. RUN

    /// The meeting and timed lines of a candidate the run would read, or nil when it would
    /// skip it: the recording is gone, the meeting row is gone, its start cannot be read or
    /// its transcript has no timed line. A dry run counts audio through this same check, so
    /// what it reports cannot drift from what a run listens to.
    public func readable(
        _ candidate: SpeakerBackfillCandidate
    ) throws -> (meeting: MeetingRecord, lines: [(label: String, start: Double)])? {
        guard fileExists(candidate.recordingURL) else { return nil }
        guard let meeting = try store.meeting(id: candidate.meetingID),
              let start = Self.startDate(from: meeting.startTime) else { return nil }
        let lines = Self.labelLines(
            transcript: meeting.rawTranscript,
            timelineStart: Self.timelineStart(of: meeting, start: start)
        )
        guard !lines.isEmpty else { return nil }
        return (meeting, lines)
    }

    /// Diarizes each candidate again and reports the names it could propose.
    /// A meeting whose recording, start or transcript cannot be read is skipped
    /// and the run goes on, so one unreadable file never costs the whole review.
    public func run(
        _ candidates: [SpeakerBackfillCandidate],
        batchID: String = SpeakerBackfillService.newReviewBatchID(),
        progress: (Int, Int) -> Void = { _, _ in }
    ) async throws -> SpeakerBackfillReport {
        do {
            let report = try await runBatch(candidates, batchID: batchID, progress: progress)
            // A cancel that lands after the last meeting was written still undoes the run,
            // because its report has not reached anyone yet.
            if Task.isCancelled, !report.cancelled {
                return try abandon(report, batchID: batchID)
            }
            return report
        } catch {
            // A failed run never returns its batch id, so its rows go now or
            // they could never be undone as one review.
            try? undo(batchID: batchID)
            throw error
        }
    }

    private func runBatch(
        _ candidates: [SpeakerBackfillCandidate],
        batchID: String,
        progress: (Int, Int) -> Void
    ) async throws -> SpeakerBackfillReport {
        let settings = self.settings()
        var report = SpeakerBackfillReport(
            batchID: batchID,
            suggestions: [],
            reviewedMeetingIDs: [],
            skippedMeetingIDs: [],
            cancelled: false
        )
        guard settings.voiceMemoryEnabled else { return report }

        let thresholds = settings.thresholds
        var namesByPersonID: [String: String] = [:]
        for person in try store.peopleWithVoices() where namesByPersonID[person.personID] == nil {
            namesByPersonID[person.personID] = person.displayName
        }

        for (index, candidate) in candidates.enumerated() {
            // A cancelled review leaves nothing behind, so its rows go before the
            // report returns.
            if Task.isCancelled { return try abandon(report, batchID: batchID) }
            progress(index, candidates.count)

            guard let read = try readable(candidate) else {
                report.skippedMeetingIDs.append(candidate.meetingID)
                continue
            }
            let meeting = read.meeting
            let lines = read.lines

            let diarization: SpeakerBackfillDiarization
            do {
                diarization = try await diarize(candidate.recordingURL)
            } catch is CancellationError {
                return try abandon(report, batchID: batchID)
            } catch {
                report.skippedMeetingIDs.append(candidate.meetingID)
                continue
            }

            // The recording ends at the latest of the saved duration, the last
            // segment and the last line, so the final label still gets a span.
            let transcriptEnd = max(
                meeting.durationSeconds,
                diarization.segments.map { $0.end }.max() ?? 0,
                lines.map { $0.start }.max() ?? 0
            )
            let aligned = SpeakerBackfillAlignment.align(
                rawSegments: diarization.segments,
                labelLines: lines,
                transcriptEnd: transcriptEnd,
                minimumShare: Self.minimumShare,
                minimumSeconds: Self.minimumSeconds
            )

            let assignments = try store.speakerAssignments(meetingID: candidate.meetingID)
            let lockedRows = assignments.filter { $0.locked }
            let lockedLabels = Set(lockedRows.map(\.speakerLabel))
            let confirmedLabels = Set(
                try store.speakerVoiceprints(meetingID: candidate.meetingID)
                    .filter { $0.confirmed }
                    .map { $0.speakerLabel }
            )
            // A person already fixed to one label of this meeting is not proposed
            // for a second one.
            let lockedPeople = Set(lockedRows.map(\.personID))
            // Any row, suggested or applied, keeps its label, so a review never
            // overwrites a name that is already on screen.
            let takenLabels = Set(assignments.map(\.speakerLabel))

            var prints: [SpeakerVoiceprint] = []
            for rawID in aligned.keys.sorted() {
                guard let label = aligned[rawID] else { continue }
                guard !SpeakerVoiceprintMatcher.reservedLabels.contains(label) else { continue }
                guard !lockedLabels.contains(label) else { continue }
                // A confirmed print is the user's teaching sample and undo would not restore it.
                guard !confirmedLabels.contains(label) else { continue }
                guard let voiceprint = diarization.prints[rawID] else { continue }
                // The kept recording mixes both channels, so a print from it can
                // only ever describe the mixed route.
                prints.append(
                    SpeakerVoiceprint(
                        meetingID: candidate.meetingID,
                        route: .mixed,
                        speakerLabel: label,
                        speakerKey: "mixed:\(rawID)",
                        embedding: voiceprint.embedding,
                        modelKey: SpeakerVoiceprintModel.currentKey,
                        speechSeconds: voiceprint.speechSeconds,
                        sampleStart: voiceprint.longestStart,
                        sampleEnd: voiceprint.longestEnd,
                        batchID: batchID
                    )
                )
            }
            // A print never teaches, so every outcome of this meeting is known
            // before its prints are stored.
            var newAssignments: [SpeakerAssignment] = []
            var newSuggestions: [SpeakerBackfillSuggestion] = []
            let fresh = prints
                .filter { !takenLabels.contains($0.speakerLabel) }
                .map { stored in
                    SpeakerVoiceprintMatcher.Candidate(
                        label: stored.speakerLabel,
                        route: stored.route,
                        embedding: stored.embedding,
                        modelKey: stored.modelKey,
                        speechSeconds: stored.speechSeconds
                    )
                }
            if !fresh.isEmpty {
                let outcomes = SpeakerVoiceprintMatcher.match(
                    candidates: fresh,
                    people: try store.personVoiceSamples(minimumSeconds: thresholds.minimumTeachSeconds)
                        .filter { !lockedPeople.contains($0.personID) },
                    rejectedPersonIDsByLabel: try store.speakerRejections(meetingID: candidate.meetingID),
                    lockedLabels: lockedLabels,
                    thresholds: thresholds,
                    // A review proposes only; the operator decides what is applied.
                    autoNamingEnabled: false
                )

                for stored in prints {
                    guard let outcome = outcomes[stored.speakerLabel] else { continue }
                    let personID: String
                    let score: Float
                    switch outcome {
                    case .none:
                        continue
                    case .suggest(let matched, let matchedScore), .auto(let matched, let matchedScore):
                        personID = matched
                        score = matchedScore
                    }
                    newAssignments.append(
                        SpeakerAssignment(
                            meetingID: candidate.meetingID,
                            route: .mixed,
                            speakerLabel: stored.speakerLabel,
                            personID: personID,
                            score: score,
                            source: .voice,
                            state: .suggested,
                            locked: false,
                            batchID: batchID
                        )
                    )
                    newSuggestions.append(
                        SpeakerBackfillSuggestion(
                            meetingID: candidate.meetingID,
                            meetingTitle: meeting.title,
                            route: .mixed,
                            label: stored.speakerLabel,
                            personID: personID,
                            displayName: namesByPersonID[personID] ?? "A known voice",
                            score: score
                        )
                    )
                }
            }

            // One write stores the prints with the names they produced, so a
            // failure cannot leave prints that no later pass offers again.
            if !prints.isEmpty {
                try store.insertSpeakerCapture(prints: prints, assignments: newAssignments)
            }
            report.suggestions.append(contentsOf: newSuggestions)
            report.reviewedMeetingIDs.append(candidate.meetingID)
        }

        progress(candidates.count, candidates.count)
        report.suggestions.sort { left, right in
            if left.meetingID != right.meetingID { return left.meetingID < right.meetingID }
            return left.label < right.label
        }
        return report
    }

    /// Drops the batch of a run that stopped early. Its suggestions are gone with
    /// the rows, so the report carries none.
    private func abandon(
        _ report: SpeakerBackfillReport,
        batchID: String
    ) throws -> SpeakerBackfillReport {
        try undo(batchID: batchID)
        var cancelled = report
        cancelled.suggestions = []
        cancelled.cancelled = true
        return cancelled
    }

    // MARK: - 10. UNDO

    /// Every row a review writes keeps its batch id, including a name the operator
    /// accepted during the review, so one delete removes the whole review.
    public func undo(batchID: String, removing rejections: [(meetingID: Int64, rejection: SpeakerRejection)] = []) throws {
        try store.deleteSpeakerRows(batchID: batchID, removing: rejections)
    }

    /// Cancels a run and removes its batch whatever state it is in. A run still going drops
    /// its own rows. A run that already returned keeps its rows until this undo, because its
    /// report never reached the operator.
    public func cancel(run: Task<SpeakerBackfillReport, Error>, batchID: String) async throws {
        run.cancel()
        _ = try? await run.value
        try undo(batchID: batchID)
    }

    // MARK: - 11. HELPERS

    /// Older imports saved the start without fractional seconds, so both forms of
    /// the stamp are read.
    private static func startDate(from startTime: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: startTime) { return date }
        formatter.formatOptions.insert(.withFractionalSeconds)
        return formatter.date(from: startTime)
    }

    /// An imported file has no wall clock start, so its transcript counts from
    /// midnight; every other meeting counts from its own start.
    private static func timelineStart(of meeting: MeetingRecord, start: Date) -> Date {
        guard meeting.source == .audioImport else { return start }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.startOfDay(for: start)
    }

    /// Seconds since midnight, counted in the zone the transcript was written in.
    private static func secondsOfDay(_ date: Date, in timeZone: TimeZone) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        return (parts.hour ?? 0) * 3_600 + (parts.minute ?? 0) * 60 + (parts.second ?? 0)
    }
}
