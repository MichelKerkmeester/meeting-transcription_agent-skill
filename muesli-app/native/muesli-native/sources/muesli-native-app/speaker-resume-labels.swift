// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Resume Labels
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation
import MuesliCore

// MARK: - 2. SPEAKER RESUME LABELS
/// Keeps the speaker labels of a resumed session apart from the labels its
/// earlier session already uses.
///
/// A resumed meeting is the earlier transcript joined with the new one, and each
/// session numbers its speakers from one again, while a person's name is stored
/// per label. A label both sessions share would put one person's name on another
/// person's words, so a new label keeps an earlier label only when its voice
/// print matches that label's stored print at the automatic floor with the
/// margin. Every other new label takes a number no earlier session uses, and
/// without voice memory no voices are compared.
enum SpeakerResumeLabels {
    // MARK: - 3. SET APART
    /// Returns the session with its speaker labels moved past the numbers the
    /// earlier transcript already uses, and its routes carrying the same moves.
    static func setApart(
        _ session: MeetingSessionResult,
        meetingID: Int64,
        prior: String,
        config: AppConfig,
        store: DictationStore
    ) -> MeetingSessionResult {
        let routes = SpeakerIdentityCapture.shownRoutes(session.speakerRoutePrints, in: session.rawTranscript)
        let rows = storedRows(meetingID: meetingID, store: store)
        let used = usedLabels(prior: prior, rows: rows)
        let newLabels = SpeakerIdentityCapture.transcriptLabels(in: session.rawTranscript)

        var sameVoice: [String: String] = [:]
        if config.speakerVoiceMemoryEnabled {
            sameVoice = matchedLabels(
                routes: routes,
                prints: rows.prints,
                limits: SpeakerIdentityCapture.thresholds(from: config)
            )
        }

        let mapping = labelMapping(priorLabels: used, newLabels: newLabels, sameVoice: sameVoice)
        let relabelled = routes.map { route -> SpeakerRoutePrints in
            var route = route
            route.relabels = mapping
            return route
        }
        return MeetingSessionResult(
            title: session.title,
            originalTitle: session.originalTitle,
            calendarEventID: session.calendarEventID,
            startTime: session.startTime,
            endTime: session.endTime,
            durationSeconds: session.durationSeconds,
            rawTranscript: rewritten(session.rawTranscript, mapping: mapping),
            formattedNotes: session.formattedNotes,
            retainedRecordingURL: session.retainedRecordingURL,
            retainedRecordingError: session.retainedRecordingError,
            systemRecordingURL: session.systemRecordingURL,
            templateSnapshot: session.templateSnapshot,
            visualContext: session.visualContext,
            speakerRoutePrints: relabelled
        )
    }

    // MARK: - 4. STORED ROWS
    /// The rows the earlier session stored for this meeting.
    private struct StoredRows {
        var prints: [SpeakerVoiceprint] = []
        var assignmentLabels: Set<String> = []
        var rejectionLabels: Set<String> = []
    }

    /// A resumed session still joins its transcripts when the store cannot be
    /// read, so a failed read leaves every label without stored rows.
    private static func storedRows(meetingID: Int64, store: DictationStore) -> StoredRows {
        do {
            return StoredRows(
                prints: try store.speakerVoiceprints(meetingID: meetingID),
                assignmentLabels: Set(try store.speakerAssignments(meetingID: meetingID).map(\.speakerLabel)),
                rejectionLabels: Set(try store.speakerRejections(meetingID: meetingID).keys)
            )
        } catch {
            fputs(
                "[speaker-identity] resume labels without stored rows: \(ContentPrivacy.shared.logDescription(error))\n",
                stderr
            )
            return StoredRows()
        }
    }

    /// Every label a name could already sit on: the earlier transcript's labels
    /// plus every label the earlier session stored a print, assignment or
    /// rejection for.
    private static func usedLabels(prior: String, rows: StoredRows) -> Set<String> {
        var used = SpeakerIdentityCapture.transcriptLabels(in: prior)
        used.formUnion(rows.prints.map(\.speakerLabel))
        used.formUnion(rows.assignmentLabels)
        used.formUnion(rows.rejectionLabels)
        return used
    }

    // MARK: - 5. LABEL NUMBERS
    /// The two label forms a session numbers from one.
    private struct NumberedLabel {
        var prefix: String
        var number: Int
    }

    private static let labelPrefixes = ["Speaker", "Local speaker"]

    private static func numberedLabel(_ label: String) -> NumberedLabel? {
        for prefix in labelPrefixes {
            let head = prefix + " "
            guard label.hasPrefix(head) else { continue }
            let digits = label.dropFirst(head.count)
            guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
            guard let number = Int(digits), number > 0 else { return nil }
            return NumberedLabel(prefix: prefix, number: number)
        }
        return nil
    }

    // MARK: - 6. VOICE MATCH
    /// A fresh label kept for an earlier label, with the score that decided it.
    private struct VoiceMatch {
        var newLabel: String
        var earlierLabel: String
        var score: Float
    }

    /// Fresh label to the earlier label whose voice it shares.
    private static func matchedLabels(
        routes: [SpeakerRoutePrints],
        prints: [SpeakerVoiceprint],
        limits: SpeakerVoiceprintMatcher.Thresholds
    ) -> [String: String] {
        let earlier = earlierVoicePrints(prints, minimumSeconds: limits.minimumSuggestSeconds)
        guard !earlier.isEmpty else { return [:] }

        var pairs: [VoiceMatch] = []
        for route in routes {
            let labelsByRawID = SpeakerIdentityCapture.labelMap(for: route)
            for rawID in route.prints.keys.sorted() {
                guard let print = route.prints[rawID], let label = labelsByRawID[rawID] else { continue }
                guard let numbered = numberedLabel(label) else { continue }
                guard print.speechSeconds >= limits.minimumSuggestSeconds else { continue }
                guard let best = bestEarlierLabel(
                    embedding: print.embedding,
                    prefix: numbered.prefix,
                    earlier: earlier,
                    limits: limits
                ) else { continue }
                pairs.append(VoiceMatch(newLabel: label, earlierLabel: best.label, score: best.score))
            }
        }

        // One earlier label holds one voice, so the strongest pair keeps the label
        // and every other candidate for it is numbered afresh.
        var mapping: [String: String] = [:]
        var takenNew: Set<String> = []
        var takenEarlier: Set<String> = []
        for pair in pairs.sorted(by: { left, right in
            left.score == right.score ? left.newLabel < right.newLabel : left.score > right.score
        }) {
            guard takenNew.insert(pair.newLabel).inserted else { continue }
            guard takenEarlier.insert(pair.earlierLabel).inserted else { continue }
            mapping[pair.newLabel] = pair.earlierLabel
        }
        return mapping
    }

    /// The stored embeddings of each earlier label that may be compared: same
    /// model, and enough speech for its vector to carry a voice.
    private static func earlierVoicePrints(
        _ prints: [SpeakerVoiceprint],
        minimumSeconds: Double
    ) -> [String: [[Float]]] {
        var earlier: [String: [[Float]]] = [:]
        for print in prints {
            guard numberedLabel(print.speakerLabel) != nil else { continue }
            guard print.modelKey == SpeakerVoiceprintModel.currentKey else { continue }
            guard print.speechSeconds >= minimumSeconds else { continue }
            earlier[print.speakerLabel, default: []].append(print.embedding)
        }
        return earlier
    }

    private static func bestEarlierLabel(
        embedding: [Float],
        prefix: String,
        earlier: [String: [[Float]]],
        limits: SpeakerVoiceprintMatcher.Thresholds
    ) -> (label: String, score: Float)? {
        var scores: [(label: String, score: Float)] = []
        for (label, embeddings) in earlier {
            guard let numbered = numberedLabel(label), numbered.prefix == prefix else { continue }
            var best: Float?
            for stored in embeddings {
                guard let score = SpeakerVoiceprintMatcher.cosineSimilarity(embedding, stored) else { continue }
                if let current = best {
                    best = max(current, score)
                } else {
                    best = score
                }
            }
            guard let best else { continue }
            scores.append((label, best))
        }
        scores.sort { left, right in
            left.score == right.score ? left.label < right.label : left.score > right.score
        }
        guard let top = scores.first, top.score >= limits.autoSimilarity else { return nil }
        guard scores.count > 1 else { return top }
        // A close second label cannot say which earlier voice spoke, so the floor
        // alone is not enough.
        guard top.score - scores[1].score >= limits.margin else { return nil }
        return top
    }

    // MARK: - 7. LABEL MAPPING
    /// Fresh label to the label its line shows after the join. A prefix the
    /// earlier transcript never numbered leaves its fresh labels untouched.
    private static func labelMapping(
        priorLabels: Set<String>,
        newLabels: Set<String>,
        sameVoice: [String: String]
    ) -> [String: String] {
        var highest: [String: Int] = [:]
        for label in priorLabels {
            guard let numbered = numberedLabel(label) else { continue }
            highest[numbered.prefix] = max(highest[numbered.prefix] ?? 0, numbered.number)
        }

        var mapping: [String: String] = [:]
        for prefix in labelPrefixes {
            let fresh = newLabels.compactMap { label -> (label: String, number: Int)? in
                guard let numbered = numberedLabel(label), numbered.prefix == prefix else { return nil }
                return (label, numbered.number)
            }.sorted { $0.number < $1.number }
            guard let last = highest[prefix], !fresh.isEmpty else { continue }
            var next = last + 1
            for entry in fresh {
                if let earlier = sameVoice[entry.label] {
                    mapping[entry.label] = earlier
                } else {
                    mapping[entry.label] = "\(prefix) \(next)"
                    next += 1
                }
            }
        }
        return mapping
    }

    // MARK: - 8. TRANSCRIPT REWRITE
    private static func rewritten(_ transcript: String, mapping: [String: String]) -> String {
        guard !mapping.isEmpty else { return transcript }
        let lines = transcript.split(separator: "\n", omittingEmptySubsequences: false)
        let mapped = lines.map { line -> String in
            guard let range = labelRange(in: line) else { return String(line) }
            guard let label = mapping[String(line[range])] else { return String(line) }
            return String(line[line.startIndex..<range.lowerBound]) + label + String(line[range.upperBound...])
        }
        return mapped.joined(separator: "\n")
    }

    /// The label span of a "[time] Label: text" line, the shape the label reader
    /// takes for the same transcript.
    private static func labelRange(in line: Substring) -> Range<Substring.Index>? {
        guard line.first == "[" else { return nil }
        guard let bracket = line.firstIndex(of: "]") else { return nil }
        let afterBracket = line.index(after: bracket)
        guard line[afterBracket...].hasPrefix(" ") else { return nil }
        let start = line.index(after: afterBracket)
        guard let separator = line.range(of: ": ", range: start..<line.endIndex) else { return nil }
        return start..<separator.lowerBound
    }
}
