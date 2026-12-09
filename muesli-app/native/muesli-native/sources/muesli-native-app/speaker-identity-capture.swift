// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Identity Capture
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import FluidAudio
import Foundation
import MuesliCore

// MARK: - 2. SPEAKER ROUTE PRINTS
/// The voice prints of one diarized audio route, with the segments its labels
/// came from.
struct SpeakerRoutePrints: Sendable {
    var route: SpeakerAudioRoute
    var prints: [String: SpeakerPrint]
    var segments: [TimedSpeakerSegment]
    /// Formatter label to the label the saved transcript uses, so a resumed
    /// session's prints follow its renumbered lines.
    var relabels: [String: String]

    init(route: SpeakerAudioRoute, prints: [String: SpeakerPrint], segments: [TimedSpeakerSegment],
         relabels: [String: String] = [:]) {
        self.route = route
        self.prints = prints
        self.segments = segments
        self.relabels = relabels
    }
}

// MARK: - 3. SPEAKER IDENTITY CAPTURE
/// Stores the voice prints a finished meeting offers and names the labels that
/// already match a known person.
///
/// A capture never teaches the store. Every print is written unconfirmed and
/// without a person, so only an explicit user confirmation can turn a label
/// into a taught sample.
enum SpeakerIdentityCapture {

    /// What one capture stored and how many labels it could name.
    struct Result: Sendable, Equatable {
        var storedPrints: Int
        var applied: Int
        var suggested: Int

        static let empty = Result(storedPrints: 0, applied: 0, suggested: 0)
    }

    /// The prints one capture would store, with the names it must leave alone.
    struct Proposal: Sendable {
        var batchID: String
        var prints: [SpeakerVoiceprint]
        var lockedLabels: Set<String>
        var lockedPeople: Set<String>
    }

    /// Raw diarizer ID to the label the transcript shows. The mapping repeats
    /// the formatter, because a print is only useful when it names a label a
    /// reader can see in the saved transcript.
    static func labelMap(for routePrints: SpeakerRoutePrints) -> [String: String] {
        let formatterLabels: [String: String]
        switch routePrints.route {
        case .system, .mixed:
            formatterLabels = TranscriptFormatter.speakerLabelMap(for: routePrints.segments, prefix: "Speaker")
        case .microphone:
            // The microphone splits into local voices only when the room held
            // several; otherwise the whole channel stays with its owner.
            if let local = SpeakerAttribution.localDiarization(from: routePrints.segments) {
                formatterLabels = TranscriptFormatter.speakerLabelMap(for: local, prefix: "Local speaker")
            } else {
                formatterLabels = [:]
            }
        }
        return formatterLabels.mapValues { routePrints.relabels[$0] ?? $0 }
    }

    static func transcriptLabels(in transcript: String) -> Set<String> {
        var labels: Set<String> = []
        // The separator is a string, as in SpeakerNameLayer.resolve: a carriage
        // return and a newline read as one character, so a character split would
        // treat a CRLF transcript as a single line.
        for rawLine in transcript.components(separatedBy: "\n") {
            var line = Substring(rawLine)
            if line.last == "\r" {
                line = line.dropLast()
            }
            guard line.first == "[" else { continue }
            guard let bracket = line.firstIndex(of: "]") else { continue }
            let afterBracket = line[line.index(after: bracket)...]
            guard afterBracket.hasPrefix(" ") else { continue }
            let spoken = afterBracket.dropFirst()
            guard let separator = spoken.range(of: ": ") else { continue }
            let label = spoken[spoken.startIndex..<separator.lowerBound]
            guard !label.isEmpty else { continue }
            labels.insert(String(label))
        }
        return labels
    }

    /// The prints of each route whose label the transcript shows, with routes left empty dropped.
    /// A resumed meeting's new prints may only name labels its own session shows.
    static func shownRoutes(_ routes: [SpeakerRoutePrints], in transcript: String) -> [SpeakerRoutePrints] {
        let shown = transcriptLabels(in: transcript)
        return routes.compactMap { routePrints in
            let labels = labelMap(for: routePrints)
            var kept = routePrints
            kept.prints = routePrints.prints.filter { rawID, _ in
                guard let label = labels[rawID] else { return false }
                return shown.contains(label)
            }
            return kept.prints.isEmpty ? nil : kept
        }
    }

    static func thresholds(from config: AppConfig) -> SpeakerVoiceprintMatcher.Thresholds {
        SpeakerVoiceprintMatcher.Thresholds(
            suggestSimilarity: Float(config.speakerSuggestSimilarity),
            autoSimilarity: Float(config.speakerAutoNameSimilarity),
            margin: Float(config.speakerMatchMargin),
            minimumSuggestSeconds: config.speakerMinimumSuggestSeconds,
            minimumTeachSeconds: config.speakerMinimumTeachSeconds
        )
    }

    /// The unstored prints a transcript can show, one per visible label, skipping reserved and
    /// skipped labels. Capture, the import preview and re-transcription share this rule.
    static func candidateVoiceprints(
        meetingID: Int64,
        transcript: String,
        routes: [SpeakerRoutePrints],
        skippingLabels: Set<String>,
        batchID: String?,
        now: Date
    ) -> [SpeakerVoiceprint] {
        let shown = transcriptLabels(in: transcript)

        var prints: [SpeakerVoiceprint] = []
        var claimedLabels: Set<String> = []
        for routePrints in routes {
            let labelsByRawID = labelMap(for: routePrints)
            for rawID in routePrints.prints.keys.sorted() {
                guard let voiceprint = routePrints.prints[rawID] else { continue }
                guard let label = labelsByRawID[rawID] else { continue }
                guard shown.contains(label) else { continue }
                guard !skippingLabels.contains(label) else { continue }
                guard !SpeakerVoiceprintMatcher.reservedLabels.contains(label) else { continue }
                guard claimedLabels.insert(label).inserted else { continue }
                prints.append(
                    SpeakerVoiceprint(
                        meetingID: meetingID,
                        route: routePrints.route,
                        speakerLabel: label,
                        speakerKey: "\(routePrints.route.rawValue):\(rawID)",
                        personID: nil,
                        confirmed: false,
                        embedding: voiceprint.embedding,
                        modelKey: SpeakerVoiceprintModel.currentKey,
                        speechSeconds: voiceprint.speechSeconds,
                        sampleStart: voiceprint.longestStart,
                        sampleEnd: voiceprint.longestEnd,
                        batchID: batchID,
                        createdAt: now
                    )
                )
            }
        }
        return prints
    }

    /// A confirmed print is a user's teaching sample, so a later capture leaves its
    /// label alone.
    static func confirmedLabels(meetingID: Int64, store: DictationStore) throws -> Set<String> {
        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        return Set(prints.filter { $0.confirmed }.map { $0.speakerLabel })
    }

    /// Picks the prints a capture would store for one meeting. Reads the store and writes nothing.
    static func proposal(meetingID: Int64, transcript: String, routes: [SpeakerRoutePrints],
                         store: DictationStore, now: Date) throws -> Proposal {
        let existing = try store.speakerAssignments(meetingID: meetingID)
        let lockedRows = existing.filter { $0.locked }
        let lockedLabels = Set(lockedRows.map { $0.speakerLabel })
        // A person already fixed to one label of this meeting is not proposed for
        // a second one.
        let lockedPeople = Set(lockedRows.map { $0.personID })
        let batchID = UUID().uuidString
        let teachingLabels = try confirmedLabels(meetingID: meetingID, store: store)
        let prints = candidateVoiceprints(meetingID: meetingID, transcript: transcript, routes: routes,
                                          skippingLabels: lockedLabels.union(teachingLabels),
                                          batchID: batchID, now: now)
        return Proposal(batchID: batchID, prints: prints, lockedLabels: lockedLabels, lockedPeople: lockedPeople)
    }

    /// The names the matcher gives a proposal's prints, in print order. Reads the store and writes nothing.
    static func proposedAssignments(for proposal: Proposal, meetingID: Int64, config: AppConfig,
                                    store: DictationStore) throws -> [SpeakerAssignment] {
        let limits = thresholds(from: config)
        let people = try store.personVoiceSamples(minimumSeconds: limits.minimumTeachSeconds)
            .filter { !proposal.lockedPeople.contains($0.personID) }
        let outcomes = SpeakerVoiceprintMatcher.match(
            candidates: proposal.prints.map { voiceprint in
                SpeakerVoiceprintMatcher.Candidate(
                    label: voiceprint.speakerLabel,
                    route: voiceprint.route,
                    embedding: voiceprint.embedding,
                    modelKey: voiceprint.modelKey,
                    speechSeconds: voiceprint.speechSeconds
                )
            },
            people: people,
            rejectedPersonIDsByLabel: try store.speakerRejections(meetingID: meetingID),
            lockedLabels: proposal.lockedLabels,
            thresholds: limits,
            autoNamingEnabled: config.speakerAutoNamingEnabled
        )

        var assignments: [SpeakerAssignment] = []
        for voiceprint in proposal.prints {
            guard let outcome = outcomes[voiceprint.speakerLabel] else { continue }
            switch outcome {
            case .none:
                continue
            case .auto(let personID, let score):
                assignments.append(
                    SpeakerAssignment(
                        meetingID: meetingID,
                        route: voiceprint.route,
                        speakerLabel: voiceprint.speakerLabel,
                        personID: personID,
                        score: score,
                        source: .voice,
                        state: .applied,
                        locked: false,
                        batchID: proposal.batchID
                    )
                )
            case .suggest(let personID, let score):
                assignments.append(
                    SpeakerAssignment(
                        meetingID: meetingID,
                        route: voiceprint.route,
                        speakerLabel: voiceprint.speakerLabel,
                        personID: personID,
                        score: score,
                        source: .voice,
                        state: .suggested,
                        locked: false,
                        batchID: proposal.batchID
                    )
                )
            }
        }
        return assignments
    }

    /// Capture is a side effect of a finished meeting, so it reports what it did
    /// and never interrupts the caller with an error.
    @discardableResult
    static func capture(
        meetingID: Int64,
        transcript: String,
        routes: [SpeakerRoutePrints],
        config: AppConfig,
        store: DictationStore,
        now: Date = Date()
    ) -> Result {
        guard config.speakerVoiceMemoryEnabled else { return .empty }
        guard routes.contains(where: { !$0.prints.isEmpty }) else { return .empty }

        do {
            return try storeAndMatch(
                meetingID: meetingID,
                transcript: transcript,
                routes: routes,
                config: config,
                store: store,
                now: now
            )
        } catch {
            fputs("[speaker-identity] capture failed: \(ContentPrivacy.shared.logDescription(error))\n", stderr)
            return .empty
        }
    }

    private static func storeAndMatch(
        meetingID: Int64,
        transcript: String,
        routes: [SpeakerRoutePrints],
        config: AppConfig,
        store: DictationStore,
        now: Date
    ) throws -> Result {
        let started = Date()

        let planned = try proposal(
            meetingID: meetingID,
            transcript: transcript,
            routes: routes,
            store: store,
            now: now
        )
        guard !planned.prints.isEmpty else { return .empty }

        // Matching reads the samples before this capture writes, the order the stop step uses,
        // so a print that replaces a confirmed sample cannot change the names the summary showed.
        let rows = try proposedAssignments(
            for: planned,
            meetingID: meetingID,
            config: config,
            store: store
        )
        let stored = try store.insertSpeakerCapture(prints: planned.prints, assignments: rows)
        let applied = rows.filter { $0.state == .applied }.count
        let suggested = rows.count - applied

        let elapsed = Int((Date().timeIntervalSince(started) * 1000).rounded())
        fputs(
            "[speaker-identity] stored \(stored) prints, \(applied) applied, \(suggested) suggested in \(elapsed) ms\n",
            stderr
        )
        return Result(storedPrints: stored, applied: applied, suggested: suggested)
    }
}
