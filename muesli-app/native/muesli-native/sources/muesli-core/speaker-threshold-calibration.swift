// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Threshold Calibration
// ───────────────────────────────────────────────────────────────
import Foundation

/// Replays the naming thresholds over confirmed samples with one meeting held
/// out at a time, reported as counts and rates only.
///
/// Holding a meeting out treats it as if it were still new, so a rate says how
/// the thresholds behave on untaught material. Rows carry no person id, name or
/// vector, so a report can be shown without exposing meeting content.
public enum SpeakerThresholdCalibration {
    public struct Row: Sendable, Equatable {
        public var threshold: Float
        public var right: Int
        public var wrong: Int
        public var unnamed: Int

        public init(threshold: Float, right: Int, wrong: Int, unnamed: Int) {
            self.threshold = threshold
            self.right = right
            self.wrong = wrong
            self.unnamed = unnamed
        }

        public var total: Int { right + wrong + unnamed }

        /// Share of samples named with the person they were taught as.
        public var rightRate: Double { rate(right) }

        /// Share of samples named with a person they do not belong to.
        public var wrongRate: Double { rate(wrong) }

        /// Share of samples the thresholds left unnamed.
        public var unnamedRate: Double { rate(unnamed) }

        private func rate(_ count: Int) -> Double {
            guard total > 0 else { return 0 }
            return Double(count) / Double(total)
        }
    }

    /// Speech length assumed for calibration, long enough to clear the taught
    /// speech floor at every step.
    private static let assumedSpeechSeconds: Double = 3600

    public static func leaveOneMeetingOut(
        samples: [(meetingID: Int64, personID: String, embedding: [Float], modelKey: String)],
        steps: [Float],
        margin: Float
    ) -> [Row] {
        guard !steps.isEmpty else { return [] }

        var rights = [Int](repeating: 0, count: steps.count)
        var wrongs = [Int](repeating: 0, count: steps.count)
        var unnamed = [Int](repeating: 0, count: steps.count)

        let meetings = meetingIDsInOrder(of: samples)
        for meetingID in meetings {
            let people = peopleOutside(meetingID: meetingID, samples: samples)
            let heldOut = samples.enumerated().filter { $0.element.meetingID == meetingID }

            for (stepIndex, step) in steps.enumerated() {
                let thresholds = SpeakerVoiceprintMatcher.Thresholds(
                    suggestSimilarity: step,
                    autoSimilarity: step,
                    margin: margin,
                    minimumSuggestSeconds: 0,
                    minimumTeachSeconds: 0
                )

                for (index, sample) in heldOut {
                    let candidate = SpeakerVoiceprintMatcher.Candidate(
                        label: "sample-\(index)",
                        route: .mixed,
                        embedding: sample.embedding,
                        modelKey: sample.modelKey,
                        speechSeconds: assumedSpeechSeconds
                    )
                    let outcomes = SpeakerVoiceprintMatcher.match(
                        candidates: [candidate],
                        people: people,
                        rejectedPersonIDsByLabel: [:],
                        lockedLabels: [],
                        thresholds: thresholds,
                        autoNamingEnabled: true
                    )

                    // A label the matcher never answered counts as unnamed, so
                    // every sample lands in exactly one bucket.
                    guard let outcome = outcomes[candidate.label] else {
                        unnamed[stepIndex] += 1
                        continue
                    }

                    if let namedPersonID = namedPersonID(of: outcome) {
                        if namedPersonID == sample.personID {
                            rights[stepIndex] += 1
                        } else {
                            wrongs[stepIndex] += 1
                        }
                    } else {
                        unnamed[stepIndex] += 1
                    }
                }
            }
        }

        return steps.indices.map { index in
            Row(
                threshold: steps[index],
                right: rights[index],
                wrong: wrongs[index],
                unnamed: unnamed[index]
            )
        }
    }

    private static func meetingIDsInOrder(
        of samples: [(meetingID: Int64, personID: String, embedding: [Float], modelKey: String)]
    ) -> [Int64] {
        var seen: Set<Int64> = []
        var meetings: [Int64] = []
        for sample in samples {
            if seen.insert(sample.meetingID).inserted {
                meetings.append(sample.meetingID)
            }
        }
        return meetings
    }

    /// Groups every other meeting by person once, so the per-sample loop reuses
    /// it instead of regrouping for each step.
    private static func peopleOutside(
        meetingID: Int64,
        samples: [(meetingID: Int64, personID: String, embedding: [Float], modelKey: String)]
    ) -> [SpeakerVoiceprintMatcher.PersonSamples] {
        var byPerson: [String: [SpeakerVoiceprintMatcher.PersonSamples.Sample]] = [:]
        for sample in samples where sample.meetingID != meetingID {
            let taught = SpeakerVoiceprintMatcher.PersonSamples.Sample(
                embedding: sample.embedding,
                modelKey: sample.modelKey,
                speechSeconds: assumedSpeechSeconds
            )
            byPerson[sample.personID, default: []].append(taught)
        }
        return byPerson.keys.sorted().map { personID in
            SpeakerVoiceprintMatcher.PersonSamples(
                personID: personID,
                samples: byPerson[personID] ?? []
            )
        }
    }

    private static func namedPersonID(of outcome: SpeakerVoiceprintMatcher.Outcome) -> String? {
        switch outcome {
        case .auto(let personID, _), .suggest(let personID, _):
            return personID
        case .none:
            return nil
        }
    }
}
