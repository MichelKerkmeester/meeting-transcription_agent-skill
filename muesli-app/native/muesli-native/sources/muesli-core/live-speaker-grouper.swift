// ───────────────────────────────────────────────────────────────
// MODULE: Live Speaker Grouper
// ───────────────────────────────────────────────────────────────
import Foundation

/// Groups the voice embeddings of live audio chunks into in-meeting voices.
///
/// A chunk joins the most similar group at or above the grouping floor, otherwise it opens a
/// candidate. A candidate becomes a voice once it holds enough chunks or enough speech seconds.
/// The number of groups is capped so a long meeting keeps bounded memory. A full table reuses the
/// slot of its least recently touched candidate, so a late voice still gets one unless every slot
/// already holds a confirmed voice.
public struct LiveSpeakerGrouper: Sendable {

    private struct Group: Sendable {
        var sum: [Float]
        var count: Int
        var seconds: Double
        var voice: Int?
        var lastTouched: Int
    }

    private let groupingSimilarity: Float
    private let candidateSegments: Int
    private let candidateSeconds: Double
    private let maximumVoices: Int
    private var dimension: Int?
    private var groups: [Group]
    private var voiceGroups: [Int]
    private var touchCount: Int

    public init(
        groupingSimilarity: Float,
        candidateSegments: Int,
        candidateSeconds: Double,
        maximumVoices: Int
    ) {
        self.groupingSimilarity = groupingSimilarity
        self.candidateSegments = max(1, candidateSegments)
        self.candidateSeconds = candidateSeconds
        self.maximumVoices = max(0, maximumVoices)
        self.dimension = nil
        self.groups = []
        self.voiceGroups = []
        self.touchCount = 0
    }

    /// Number of confirmed voices.
    public var voiceCount: Int { voiceGroups.count }

    public mutating func add(embedding: [Float], seconds: Double) -> Int? {
        guard seconds.isFinite, seconds >= 0 else { return nil }
        guard let unit = Self.unitVector(embedding) else { return nil }
        if let dimension, dimension != unit.count { return nil }

        var bestPosition: Int?
        var bestSimilarity = -Float.infinity
        for (position, group) in groups.enumerated() {
            guard let similarity = SpeakerVoiceprintMatcher.cosineSimilarity(group.sum, unit) else {
                continue
            }
            // A strict comparison keeps the earlier group when two groups score the same.
            if similarity > bestSimilarity {
                bestSimilarity = similarity
                bestPosition = position
            }
        }

        let touched: Int
        if let bestPosition, bestSimilarity >= groupingSimilarity {
            touched = bestPosition
            for index in 0..<unit.count {
                groups[touched].sum[index] += unit[index]
            }
            groups[touched].count += 1
            groups[touched].seconds += seconds
        } else if groups.count < maximumVoices {
            groups.append(Group(sum: unit, count: 1, seconds: seconds, voice: nil, lastTouched: 0))
            touched = groups.count - 1
        } else if let recyclable = Self.leastRecentlyTouchedCandidate(in: groups) {
            // Reusing the slot in place keeps every voice index pointing at its own group.
            touched = recyclable
            groups[touched] = Group(sum: unit, count: 1, seconds: seconds, voice: nil, lastTouched: 0)
        } else {
            return nil
        }

        touchCount += 1
        groups[touched].lastTouched = touchCount
        dimension = unit.count

        if groups[touched].voice == nil,
           groups[touched].count >= candidateSegments || groups[touched].seconds >= candidateSeconds {
            let voice = voiceGroups.count
            groups[touched].voice = voice
            voiceGroups.append(touched)
        }

        return groups[touched].voice
    }

    public func centroid(of voice: Int) -> [Float]? {
        guard let position = groupPosition(of: voice) else { return nil }
        return Self.unitVector(groups[position].sum)
    }

    public func seconds(of voice: Int) -> Double? {
        guard let position = groupPosition(of: voice) else { return nil }
        return groups[position].seconds
    }

    private func groupPosition(of voice: Int) -> Int? {
        guard voiceGroups.indices.contains(voice) else { return nil }
        return voiceGroups[voice]
    }

    /// Returns the position of the candidate touched longest ago, or nil when every group is a voice.
    private static func leastRecentlyTouchedCandidate(in groups: [Group]) -> Int? {
        var candidate: Int?
        var oldest = Int.max
        for (position, group) in groups.enumerated() where group.voice == nil {
            // A strict comparison keeps the lowest position when several candidates tie.
            if group.lastTouched < oldest {
                oldest = group.lastTouched
                candidate = position
            }
        }
        return candidate
    }

    /// Returns the embedding scaled to unit length, or nil when it cannot be scaled.
    private static func unitVector(_ embedding: [Float]) -> [Float]? {
        guard !embedding.isEmpty else { return nil }
        var sumOfSquares = 0.0
        for value in embedding {
            guard value.isFinite else { return nil }
            let scaled = Double(value)
            sumOfSquares += scaled * scaled
        }
        let norm = sumOfSquares.squareRoot()
        guard norm.isFinite, norm > 0 else { return nil }
        return embedding.map { Float(Double($0) / norm) }
    }
}
