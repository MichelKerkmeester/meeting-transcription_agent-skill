// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Voiceprint Matcher
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation

// MARK: - 2. AUDIO ROUTE
/// Route a speaker voice was recorded from.
public enum SpeakerAudioRoute: String, Sendable, CaseIterable {
    case system
    case microphone
    case mixed
}

// MARK: - 3. VOICEPRINT MODEL
/// Identity of the embedding model that defines a voice print vector.
public enum SpeakerVoiceprintModel {
    public static let currentKey = "fluidaudio-0.17.3/wespeaker/256"
    public static let dimension = 256
}

// MARK: - 4. SPEAKER VOICEPRINT MATCHER
/// Decides, per speaker label, whether a meeting voice can be named after a
/// known person.
///
/// Every label carries one candidate print. A person scores by their best
/// stored sample that shares the candidate model key and vector dimension and
/// that carries enough taught speech, so prints from different models are
/// never compared. The pass stays conservative: it proposes a name only for a
/// clear lead above the similarity floor and never gives one person two labels.
public enum SpeakerVoiceprintMatcher {

    public struct Thresholds: Sendable, Equatable {
        public var suggestSimilarity: Float
        public var autoSimilarity: Float
        public var margin: Float
        public var minimumSuggestSeconds: Double
        public var minimumTeachSeconds: Double

        public init(
            suggestSimilarity: Float = 0.50,
            autoSimilarity: Float = 0.60,
            margin: Float = 0.05,
            minimumSuggestSeconds: Double = 3,
            minimumTeachSeconds: Double = 10
        ) {
            self.suggestSimilarity = suggestSimilarity
            self.autoSimilarity = autoSimilarity
            self.margin = margin
            self.minimumSuggestSeconds = minimumSuggestSeconds
            self.minimumTeachSeconds = minimumTeachSeconds
        }
    }

    public struct Candidate: Sendable, Equatable {
        public var label: String
        public var route: SpeakerAudioRoute
        public var embedding: [Float]
        public var modelKey: String
        public var speechSeconds: Double

        public init(
            label: String,
            route: SpeakerAudioRoute,
            embedding: [Float],
            modelKey: String,
            speechSeconds: Double
        ) {
            self.label = label
            self.route = route
            self.embedding = embedding
            self.modelKey = modelKey
            self.speechSeconds = speechSeconds
        }
    }

    public struct PersonSamples: Sendable, Equatable {
        public struct Sample: Sendable, Equatable {
            public var embedding: [Float]
            public var modelKey: String
            public var speechSeconds: Double

            public init(embedding: [Float], modelKey: String, speechSeconds: Double) {
                self.embedding = embedding
                self.modelKey = modelKey
                self.speechSeconds = speechSeconds
            }
        }

        public var personID: String
        public var samples: [Sample]

        public init(personID: String, samples: [Sample]) {
            self.personID = personID
            self.samples = samples
        }
    }

    public enum Outcome: Sendable, Equatable {
        case none(String)
        case suggest(personID: String, score: Float)
        case auto(personID: String, score: Float)
    }

    public static let reservedLabels: Set<String> = [
        "You",
        "Others",
        "Local speaker",
        "Multiple speakers",
        "Unknown speaker",
    ]

    // MARK: - 5. COSINE SIMILARITY

    public static func cosineSimilarity(_ a: [Float], _ b: [Float]) -> Float? {
        guard !a.isEmpty, a.count == b.count else { return nil }

        var dot = 0.0
        var normA = 0.0
        var normB = 0.0
        for index in 0..<a.count {
            let first = a[index]
            let second = b[index]
            guard first.isFinite, second.isFinite else { return nil }
            let left = Double(first)
            let right = Double(second)
            dot += left * right
            normA += left * left
            normB += right * right
        }

        guard normA > 0, normB > 0 else { return nil }
        let similarity = dot / (normA.squareRoot() * normB.squareRoot())
        guard similarity.isFinite else { return nil }
        return Float(min(max(similarity, -1), 1))
    }

    // MARK: - 6. MATCHING

    public static func match(
        candidates: [Candidate],
        people: [PersonSamples],
        rejectedPersonIDsByLabel: [String: Set<String>],
        lockedLabels: Set<String>,
        thresholds: Thresholds,
        autoNamingEnabled: Bool
    ) -> [String: Outcome] {
        var outcomes: [String: Outcome] = [:]
        var proposals: [Proposal] = []

        for candidate in candidates {
            let label = candidate.label
            // A label holds one outcome, so the first candidate for a repeated
            // label decides it.
            guard outcomes[label] == nil else { continue }

            if reservedLabels.contains(label) {
                outcomes[label] = .none("reserved")
                continue
            }
            if lockedLabels.contains(label) {
                outcomes[label] = .none("locked")
                continue
            }
            guard isUsableEmbedding(candidate.embedding) else {
                outcomes[label] = .none("invalid")
                continue
            }
            if candidate.speechSeconds < thresholds.minimumSuggestSeconds {
                outcomes[label] = .none("short")
                continue
            }

            let scores = rankedScores(
                for: candidate,
                people: people,
                rejectedPersonIDs: rejectedPersonIDsByLabel[label] ?? [],
                thresholds: thresholds
            )
            guard let best = scores.first else {
                outcomes[label] = .none("no match")
                continue
            }
            if best.score < thresholds.suggestSimilarity {
                outcomes[label] = .none("below floor")
                continue
            }
            if scores.count > 1, best.score - scores[1].score < thresholds.margin {
                outcomes[label] = .none("ambiguous")
                continue
            }

            let namesAutomatically = autoNamingEnabled && best.score >= thresholds.autoSimilarity
            let proposal: Outcome = namesAutomatically
                ? .auto(personID: best.personID, score: best.score)
                : .suggest(personID: best.personID, score: best.score)
            outcomes[label] = proposal
            proposals.append(Proposal(label: label, personID: best.personID, score: best.score))
        }

        // One person may name only one label, so the strongest claim wins and
        // the remaining labels stay unnamed.
        proposals.sort { left, right in
            if left.score != right.score { return left.score > right.score }
            return left.label < right.label
        }
        var claimedPeople: Set<String> = []
        for proposal in proposals {
            if claimedPeople.insert(proposal.personID).inserted { continue }
            outcomes[proposal.label] = .none("conflict")
        }

        return outcomes
    }

    // MARK: - 7. SCORING

    private struct Score {
        let personID: String
        let score: Float
    }

    private struct Proposal {
        let label: String
        let personID: String
        let score: Float
    }

    private static func rankedScores(
        for candidate: Candidate,
        people: [PersonSamples],
        rejectedPersonIDs: Set<String>,
        thresholds: Thresholds
    ) -> [Score] {
        var scores: [Score] = []
        for person in people {
            guard !rejectedPersonIDs.contains(person.personID) else { continue }

            var best: Float?
            for sample in person.samples {
                guard sample.modelKey == candidate.modelKey else { continue }
                guard sample.embedding.count == candidate.embedding.count else { continue }
                guard sample.speechSeconds >= thresholds.minimumTeachSeconds else { continue }
                guard let similarity = cosineSimilarity(candidate.embedding, sample.embedding) else { continue }
                if let current = best, current >= similarity { continue }
                best = similarity
            }

            if let best {
                scores.append(Score(personID: person.personID, score: best))
            }
        }

        scores.sort { left, right in
            if left.score != right.score { return left.score > right.score }
            return left.personID < right.personID
        }
        return scores
    }

    private static func isUsableEmbedding(_ embedding: [Float]) -> Bool {
        guard !embedding.isEmpty else { return false }
        var sumOfSquares = 0.0
        for value in embedding {
            guard value.isFinite else { return false }
            let scaled = Double(value)
            sumOfSquares += scaled * scaled
        }
        return sumOfSquares > 0
    }
}
