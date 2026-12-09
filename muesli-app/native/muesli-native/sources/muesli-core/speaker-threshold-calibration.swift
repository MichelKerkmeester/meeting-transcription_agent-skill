// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Threshold Calibration
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation

// MARK: - 2. SPEAKER THRESHOLD CALIBRATION
/// Replays the naming thresholds over confirmed samples with one meeting held
/// out at a time, reported as counts and rates only.
///
/// Holding a meeting out treats it as if it were still new, so a rate says how
/// the thresholds behave on untaught material. Rows carry no person id, name or
/// vector, so a report can be shown without exposing meeting content.
public enum SpeakerThresholdCalibration {
    // MARK: - 3. ROW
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

    // MARK: - 4. SAMPLE
    /// One confirmed naming sample, carrying the speech it was captured on.
    public struct Sample: Sendable, Equatable {
        public var meetingID: Int64
        public var personID: String
        public var embedding: [Float]
        public var modelKey: String
        public var speechSeconds: Double

        public init(
            meetingID: Int64,
            personID: String,
            embedding: [Float],
            modelKey: String,
            speechSeconds: Double
        ) {
            self.meetingID = meetingID
            self.personID = personID
            self.embedding = embedding
            self.modelKey = modelKey
            self.speechSeconds = speechSeconds
        }
    }

    /// Speech length assumed for samples that arrive without one, long enough to
    /// clear both floors.
    private static let assumedSpeechSeconds: Double = 3600

    // MARK: - 5. LEAVE ONE MEETING OUT

    /// Replays the thresholds over samples that carry their own speech length. As in the
    /// app, a sample under the suggest floor cannot be named and one under the teach floor
    /// cannot teach.
    public static func leaveOneMeetingOut(
        samples: [Sample],
        steps: [Float],
        margin: Float,
        minimumSuggestSeconds: Double,
        minimumTeachSeconds: Double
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
                    minimumSuggestSeconds: minimumSuggestSeconds,
                    minimumTeachSeconds: minimumTeachSeconds
                )
                let candidates = heldOut.map { entry in
                    SpeakerVoiceprintMatcher.Candidate(
                        label: sampleLabel(entry.offset),
                        route: .mixed,
                        embedding: entry.element.embedding,
                        modelKey: entry.element.modelKey,
                        speechSeconds: entry.element.speechSeconds
                    )
                }

                // The matcher settles conflicts inside one call, so a meeting is
                // replayed in a single call to let one person name one label.
                let outcomes = SpeakerVoiceprintMatcher.match(
                    candidates: candidates,
                    people: people,
                    rejectedPersonIDsByLabel: [:],
                    lockedLabels: [],
                    thresholds: thresholds,
                    autoNamingEnabled: true
                )

                for (index, sample) in heldOut {
                    // A label the matcher left unnamed counts as unnamed, so
                    // every sample lands in exactly one bucket.
                    guard
                        let outcome = outcomes[sampleLabel(index)],
                        let namedPersonID = namedPersonID(of: outcome)
                    else {
                        unnamed[stepIndex] += 1
                        continue
                    }

                    if namedPersonID == sample.personID {
                        rights[stepIndex] += 1
                    } else {
                        wrongs[stepIndex] += 1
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

    // MARK: - 6. TUPLE SAMPLES

    /// Replays the thresholds over samples that carry no speech length of their
    /// own, treating every sample as long enough for both floors.
    public static func leaveOneMeetingOut(
        samples: [(meetingID: Int64, personID: String, embedding: [Float], modelKey: String)],
        steps: [Float],
        margin: Float
    ) -> [Row] {
        leaveOneMeetingOut(
            samples: samples.map { sample in
                Sample(
                    meetingID: sample.meetingID,
                    personID: sample.personID,
                    embedding: sample.embedding,
                    modelKey: sample.modelKey,
                    speechSeconds: assumedSpeechSeconds
                )
            },
            steps: steps,
            margin: margin,
            minimumSuggestSeconds: 0,
            minimumTeachSeconds: 0
        )
    }

    // MARK: - 7. HELD OUT SETS

    private static func meetingIDsInOrder(of samples: [Sample]) -> [Int64] {
        var seen: Set<Int64> = []
        var meetings: [Int64] = []
        for sample in samples {
            if seen.insert(sample.meetingID).inserted {
                meetings.append(sample.meetingID)
            }
        }
        return meetings
    }

    /// Groups every other meeting by person once, so the per-step loop reuses it
    /// instead of regrouping for each step.
    private static func peopleOutside(
        meetingID: Int64,
        samples: [Sample]
    ) -> [SpeakerVoiceprintMatcher.PersonSamples] {
        var byPerson: [String: [SpeakerVoiceprintMatcher.PersonSamples.Sample]] = [:]
        for sample in samples where sample.meetingID != meetingID {
            let taught = SpeakerVoiceprintMatcher.PersonSamples.Sample(
                embedding: sample.embedding,
                modelKey: sample.modelKey,
                speechSeconds: sample.speechSeconds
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

    // MARK: - 8. LABELS AND OUTCOMES

    private static func sampleLabel(_ index: Int) -> String {
        "sample-\(index)"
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
