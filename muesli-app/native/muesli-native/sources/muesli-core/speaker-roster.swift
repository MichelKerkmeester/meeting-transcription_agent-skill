// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Roster
// ───────────────────────────────────────────────────────────────
import Foundation

/// The speaker labels of one meeting with what the store holds for each: the applied
/// name, the suggestions with how sure each is, and the people ruled out. It is the read
/// model the CLI prints, and it holds no voice print, no vector and no address.
public struct SpeakerRoster: Sendable, Equatable {
    public enum Confidence: String, Sendable, Equatable {
        case high
        case medium
        case low
    }

    public struct Person: Sendable, Equatable {
        public var personID: String
        /// Nil when the stored name is only an address or a number, which is never printed.
        public var displayName: String?
        public var identifierOnly: Bool
    }

    public struct Suggestion: Sendable, Equatable {
        public var route: SpeakerAudioRoute
        public var personID: String
        public var displayName: String?
        public var identifierOnly: Bool
        public var score: Float?
        public var confidence: Confidence?
        public var batchID: String?
    }

    public struct Label: Sendable, Equatable {
        public var label: String
        public var route: SpeakerAudioRoute
        public var lineCount: Int
        public var appliedPersonID: String?
        public var appliedName: String?
        public var appliedIdentifierOnly: Bool
        public var source: SpeakerAssignment.Source?
        public var locked: Bool
        public var suggestions: [Suggestion]
        public var rejected: [Person]
        public var hasVoiceprint: Bool
        public var voiceprintConfirmed: Bool
    }

    public var meetingID: Int64
    public var title: String
    public var labels: [Label]

    /// Nil when the meeting does not exist. A label is listed when the transcript shows it
    /// or a stored print or name carries it. Reserved labels stand for a channel, never a person.
    public static func build(
        meetingID: Int64,
        store: DictationStore,
        settings: SpeakerIdentitySettings
    ) throws -> SpeakerRoster? {
        guard let meeting = try store.meeting(id: meetingID) else { return nil }
        let counts = SpeakerNameLayer.transcriptLabelCounts(in: meeting.rawTranscript)
        let prints = try store.speakerVoiceprints(meetingID: meetingID)
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        let rejections = try store.speakerRejectionRecords(meetingID: meetingID)
        let names = try store.personDisplayNames()

        var labels = Set(counts.keys)
        labels.formUnion(prints.map(\.speakerLabel))
        labels.formUnion(assignments.map(\.speakerLabel))
        labels = labels.filter { !SpeakerVoiceprintMatcher.reservedLabels.contains($0) }

        func shown(_ personID: String) -> (name: String?, identifierOnly: Bool) {
            guard let name = names[personID] else { return (nil, false) }
            let identifierOnly = SpeakerNameLayer.isIdentifierNotName(name)
            return (identifierOnly ? nil : name, identifierOnly)
        }

        let rows = labels.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { label -> Label in
            let rowAssignments = assignments.filter { $0.speakerLabel == label }
            let applied = rowAssignments.first { $0.state == .applied }
            let rowPrints = prints.filter { $0.speakerLabel == label }
            let route = applied?.route
                ?? rowPrints.first?.route
                ?? rowAssignments.first?.route
                ?? (label.hasPrefix("Local speaker") ? .microphone : .system)
            let appliedShown = applied.map { shown($0.personID) }
            let suggestions = rowAssignments.filter { $0.state == .suggested }.map { row -> Suggestion in
                let person = shown(row.personID)
                return Suggestion(
                    route: row.route,
                    personID: row.personID,
                    displayName: person.name,
                    identifierOnly: person.identifierOnly,
                    score: row.score,
                    confidence: row.score.map { confidence(for: $0, settings: settings) },
                    batchID: row.batchID
                )
            }
            let rejected = rejections.filter { $0.speakerLabel == label }.map { record -> Person in
                let person = shown(record.personID)
                return Person(personID: record.personID, displayName: person.name, identifierOnly: person.identifierOnly)
            }
            return Label(
                label: label,
                route: route,
                lineCount: counts[label] ?? 0,
                appliedPersonID: applied?.personID,
                appliedName: appliedShown?.name,
                appliedIdentifierOnly: appliedShown?.identifierOnly ?? false,
                source: applied?.source,
                locked: applied?.locked ?? false,
                suggestions: suggestions,
                rejected: rejected,
                hasVoiceprint: !rowPrints.isEmpty,
                voiceprintConfirmed: rowPrints.contains { $0.confirmed }
            )
        }
        return SpeakerRoster(meetingID: meetingID, title: meeting.title, labels: rows)
    }

    /// How sure a score is, by the same two floors the matcher uses.
    public static func confidence(for score: Float, settings: SpeakerIdentitySettings) -> Confidence {
        if score >= settings.thresholds.autoSimilarity { return .high }
        if score >= settings.thresholds.suggestSimilarity { return .medium }
        return .low
    }
}
