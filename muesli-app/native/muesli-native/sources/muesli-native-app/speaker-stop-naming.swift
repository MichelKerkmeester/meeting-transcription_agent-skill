// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Stop Naming
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// The naming pass a stopped meeting runs before its summary, and the preview of
/// what that pass would name while the meeting is still in progress.
enum SpeakerStopNaming {
    /// The transcript the summary reads, and whether this step stored the prints.
    struct Outcome: Sendable, Equatable {
        var summaryTranscript: String
        /// True when this step stored the prints, so the save step must not store them again.
        var capturedRoutes: Bool
    }

    /// Captures and matches the voice prints of a finished meeting, then renders
    /// the names it applied into the transcript the summary reads.
    static func captureThenName(
        meetingID: Int64,
        transcript: String,
        routes: [SpeakerRoutePrints],
        config: AppConfig,
        store: DictationStore
    ) -> Outcome {
        guard config.speakerVoiceMemoryEnabled else {
            return Outcome(summaryTranscript: transcript, capturedRoutes: false)
        }
        SpeakerIdentityCapture.capture(
            meetingID: meetingID,
            transcript: transcript,
            routes: routes,
            config: config,
            store: store
        )
        return Outcome(
            summaryTranscript: SpeakerNameSummaryInput.transcript(transcript, meetingID: meetingID, store: store),
            capturedRoutes: true
        )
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
