// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Stop Naming
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// The naming pass a stopped meeting runs before its summary, and the preview of
/// what that pass would name while the meeting is still in progress.
enum SpeakerStopNaming {
    /// The transcript the summary reads.
    struct Outcome: Sendable, Equatable {
        var summaryTranscript: String
    }

    /// Matches the voice prints of a finished meeting and renders the names a save
    /// would apply into the transcript the summary reads.
    ///
    /// Nothing is written here. The save step stores the prints once the meeting row
    /// is saved, so a failed save leaves the meeting's speaker rows as they were.
    static func captureThenName(
        meetingID: Int64,
        transcript: String,
        routes: [SpeakerRoutePrints],
        config: AppConfig,
        store: DictationStore
    ) -> Outcome {
        let storedOnly = {
            Outcome(summaryTranscript: SpeakerNameSummaryInput.transcript(transcript, meetingID: meetingID, store: store))
        }
        guard config.speakerVoiceMemoryEnabled, routes.contains(where: { !$0.prints.isEmpty }) else {
            return storedOnly()
        }
        do {
            let planned = try SpeakerIdentityCapture.proposal(
                meetingID: meetingID,
                transcript: transcript,
                routes: routes,
                store: store,
                now: Date()
            )
            let rows = try SpeakerIdentityCapture.proposedAssignments(
                for: planned,
                meetingID: meetingID,
                config: config,
                store: store
            )
            let personNames = Dictionary(
                try store.peopleWithVoices().map { ($0.personID, $0.displayName) },
                uniquingKeysWith: { first, _ in first }
            )
            let names = projectedNames(
                stored: try store.speakerDisplayNames(meetingID: meetingID),
                existing: try store.speakerAssignments(meetingID: meetingID),
                proposed: rows,
                personNames: personNames
            )
            return Outcome(summaryTranscript: SpeakerNameLayer.resolve(transcript: transcript, names: names))
        } catch {
            fputs(
                "[speaker-identity] stop names unavailable: \(ContentPrivacy.shared.logDescription(error))\n",
                stderr
            )
            return storedOnly()
        }
    }

    /// The names a meeting shows once a capture's proposed rows are saved. A proposed
    /// row replaces the unlocked row of its route and label and becomes the newest
    /// decision for that label, so an applied proposal names the label and a
    /// suggestion clears the name the replaced row gave it.
    static func projectedNames(
        stored: [String: String],
        existing: [SpeakerAssignment],
        proposed: [SpeakerAssignment],
        personNames: [String: String]
    ) -> [String: String] {
        var names = stored
        for row in proposed {
            let replaced = existing.first { $0.route == row.route && $0.speakerLabel == row.speakerLabel }
            if replaced?.locked == true { continue }
            if row.state == .applied {
                if let name = personNames[row.personID] { names[row.speakerLabel] = name }
                continue
            }
            guard replaced?.state == .applied else { continue }
            // Another route's applied name for the label survives the replacement.
            let survives = existing.contains {
                $0.speakerLabel == row.speakerLabel && $0.route != row.route && $0.state == .applied
            }
            if !survives { names[row.speakerLabel] = nil }
        }
        return names
    }

    /// Names the labels of a transcript that has no stored row yet, as an import
    /// has none before its summary.
    ///
    /// Nothing is written here, so the caller may ask for this preview as often as
    /// its display needs and a dismissal leaves no evidence behind.
    static func previewTranscript(
        _ transcript: String,
        routes: [SpeakerRoutePrints],
        config: AppConfig,
        store: DictationStore
    ) -> String {
        guard config.speakerVoiceMemoryEnabled, config.speakerAutoNamingEnabled else {
            return transcript
        }

        let prints = SpeakerIdentityCapture.candidateVoiceprints(
            meetingID: 0,
            transcript: transcript,
            routes: routes,
            skippingLabels: [],
            batchID: nil,
            now: Date()
        )
        guard !prints.isEmpty else { return transcript }

        do {
            let limits = SpeakerIdentityCapture.thresholds(from: config)
            let people = try store.personVoiceSamples(minimumSeconds: limits.minimumTeachSeconds)
            let outcomes = SpeakerVoiceprintMatcher.match(
                candidates: prints.map { voiceprint in
                    SpeakerVoiceprintMatcher.Candidate(
                        label: voiceprint.speakerLabel,
                        route: voiceprint.route,
                        embedding: voiceprint.embedding,
                        modelKey: voiceprint.modelKey,
                        speechSeconds: voiceprint.speechSeconds
                    )
                },
                people: people,
                rejectedPersonIDsByLabel: [:],
                lockedLabels: [],
                thresholds: limits,
                autoNamingEnabled: true
            )

            let stored = try store.peopleWithVoices()
            let personNames = Dictionary(
                stored.map { ($0.personID, $0.displayName) },
                uniquingKeysWith: { first, _ in first }
            )
            var names: [String: String] = [:]
            for (label, outcome) in outcomes {
                guard case .auto(let personID, _) = outcome else { continue }
                guard let name = personNames[personID] else { continue }
                names[label] = name
            }
            return SpeakerNameLayer.resolve(transcript: transcript, names: names)
        } catch {
            fputs(
                "[speaker-identity] summary preview unavailable: \(ContentPrivacy.shared.logDescription(error))\n",
                stderr
            )
            return transcript
        }
    }
}
