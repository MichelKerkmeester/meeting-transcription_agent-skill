// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Assignment Service
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// Why a speaker choice stated by the operator could not be applied.
public enum SpeakerAssignmentError: Error, Equatable {
    case reservedLabel
    case noSuggestion
    /// The label's name changed after the caller read it, so the write was not made.
    case changedMeanwhile
}

/// Applies the operator's choices about who a meeting speaker is, and reruns the matcher for one meeting.
///
/// A stated name outranks the matcher: it locks the label and turns the voice into teaching
/// evidence. The automatic pass instead re-derives names from the evidence that survives, so a
/// discarded or rejected voice stops naming a label.
public final class SpeakerAssignmentService {
    private let store: DictationStore
    private let settings: () -> SpeakerIdentitySettings

    public init(store: DictationStore, settings: @escaping () -> SpeakerIdentitySettings) {
        self.store = store
        self.settings = settings
    }

    /// A reserved label stands for a channel or a group, so it can never carry a person. Any other
    /// label the name layer cannot resolve is refused too, because its name would never show.
    public func assign(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String,
        expecting: SpeakerNameExpectation? = nil
    ) throws {
        guard !SpeakerVoiceprintMatcher.reservedLabels.contains(label),
              SpeakerNameLayer.isGenericSpeakerLabel(label) else {
            throw SpeakerAssignmentError.reservedLabel
        }
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: route,
            label: label,
            personID: personID,
            batchID: nil,
            expecting: expecting
        )
    }

    /// Accepting keeps the batch of the suggestion, so undoing that review also undoes this accept.
    /// `personID` names the suggestion the caller showed. When that person already holds the label, an
    /// earlier press of the same button won, so the accept is done rather than refused.
    /// The suggestion is read again inside the write, so a rejection made while this waited for the
    /// lock stands and the accept fails with `noSuggestion`. Returns false when it wrote nothing
    /// because the person already held the label.
    @discardableResult
    public func accept(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String? = nil,
        expecting: SpeakerNameExpectation? = nil
    ) throws -> Bool {
        let assignments = try store.speakerAssignments(meetingID: meetingID)
        guard let suggestion = assignments.first(where: {
            $0.route == route && $0.speakerLabel == label && $0.state == .suggested
                // A suggestion that changed since the caller read it names a person the caller never saw.
                && (personID == nil || $0.personID == personID)
        }) else {
            if let personID, assignments.contains(where: {
                $0.route == route && $0.speakerLabel == label && $0.state == .applied && $0.personID == personID
            }) {
                return false
            }
            throw SpeakerAssignmentError.noSuggestion
        }
        try store.confirmSpeaker(
            meetingID: meetingID,
            route: route,
            label: label,
            personID: suggestion.personID,
            batchID: suggestion.batchID,
            expecting: expecting,
            requiringSuggestion: true
        )
        return true
    }

    /// A rejection outranks every automatic name, so it also retracts the name and stops the voice teaching.
    /// With `requiringSuggestion` it rejects only a suggestion that still stands when the write runs,
    /// and fails with `noSuggestion` once another writer accepted or rejected it.
    public func reject(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String,
        expecting: SpeakerNameExpectation? = nil,
        requiringSuggestion: Bool = false
    ) throws {
        guard !SpeakerVoiceprintMatcher.reservedLabels.contains(label) else {
            throw SpeakerAssignmentError.reservedLabel
        }
        try store.rejectSpeaker(
            meetingID: meetingID,
            route: route,
            label: label,
            personID: personID,
            expecting: expecting,
            requiringSuggestion: requiringSuggestion
        )
    }

    /// Removes the name from one label. The label's own print stops teaching with it.
    public func clear(meetingID: Int64, route: SpeakerAudioRoute, label: String, expecting: SpeakerNameExpectation? = nil) throws {
        try store.clearSpeakerName(meetingID: meetingID, route: route, label: label, expecting: expecting)
    }

    /// Rebuilds the voice names of one meeting from the evidence that is current, keeping user names intact.
    public func rerunMatcher(meetingID: Int64) throws {
        guard settings().voiceMemoryEnabled else { return }
        try store.speakerNameTransaction { transaction in
            try rerunMatcher(meetingID: meetingID, in: transaction)
        }
    }

    /// The caller already holds the name transaction, so every read and every write here belongs to it.
    private func rerunMatcher(meetingID: Int64, in transaction: SpeakerNameTransaction) throws {
        let settings = self.settings()

        let prints = try transaction.speakerVoiceprints(meetingID: meetingID)
        let assignments = try transaction.speakerAssignments(meetingID: meetingID)
        let rejections = try transaction.speakerRejections(meetingID: meetingID)

        let lockedRows = assignments.filter { $0.locked }
        let lockedLabels = Set(lockedRows.map { $0.speakerLabel })
        // A person already fixed to one label of this meeting is not proposed for a second one.
        let lockedPeople = Set(lockedRows.map { $0.personID })

        let candidates = prints
            .filter { !lockedLabels.contains($0.speakerLabel) }
            .filter { !SpeakerVoiceprintMatcher.reservedLabels.contains($0.speakerLabel) }
            .map { voiceprint in
                SpeakerVoiceprintMatcher.Candidate(
                    label: voiceprint.speakerLabel,
                    route: voiceprint.route,
                    embedding: voiceprint.embedding,
                    modelKey: voiceprint.modelKey,
                    speechSeconds: voiceprint.speechSeconds
                )
            }
        guard !candidates.isEmpty else { return }

        let thresholds = settings.thresholds
        let people = try transaction.personVoiceSamples(minimumSeconds: thresholds.minimumTeachSeconds)
            .filter { !lockedPeople.contains($0.personID) }
        let outcomes = SpeakerVoiceprintMatcher.match(
            candidates: candidates,
            people: people,
            rejectedPersonIDsByLabel: rejections,
            lockedLabels: lockedLabels,
            thresholds: thresholds,
            autoNamingEnabled: settings.autoNamingEnabled
        )

        for candidate in candidates {
            guard let outcome = outcomes[candidate.label] else { continue }
            switch outcome {
            case .auto(let personID, let score):
                try write(
                    meetingID: meetingID,
                    candidate: candidate,
                    personID: personID,
                    score: score,
                    state: .applied,
                    in: transaction
                )
            case .suggest(let personID, let score):
                try write(
                    meetingID: meetingID,
                    candidate: candidate,
                    personID: personID,
                    score: score,
                    state: .suggested,
                    in: transaction
                )
            case .none:
                try retract(
                    meetingID: meetingID,
                    candidate: candidate,
                    assignments: assignments,
                    in: transaction
                )
            }
        }
    }

    /// Deleting a sample removes the evidence behind the person's automatic names,
    /// so those names are rebuilt from what is left. Names a user set stay. The
    /// delete, the reruns and the cleanup share one transaction, so a failure
    /// leaves the samples and the names as they were.
    public func removeVoiceSample(id: Int64, personID: String) throws {
        try store.speakerNameTransaction { transaction in
            try transaction.deleteVoiceSample(id: id)
            let meetingIDs = try transaction.meetingIDsWithAutomaticNames(personID: personID)
            try refreshAutomaticNames(meetingIDs: meetingIDs, personID: personID, in: transaction)
        }
    }

    /// The affected meetings are read first, because forgetting deletes the very
    /// rows that name the person. Their labels may then match another known voice.
    /// The read, the forget and the reruns share one transaction, so a failure
    /// leaves the samples and the names as they were.
    public func forgetVoices(personID: String) throws {
        let memoryOn = settings().voiceMemoryEnabled
        try store.speakerNameTransaction { transaction in
            let meetingIDs = try transaction.meetingIDsWithAutomaticNames(personID: personID)
            try transaction.forgetVoices(personID: personID)
            guard memoryOn else { return }
            for meetingID in meetingIDs {
                try rerunMatcher(meetingID: meetingID, in: transaction)
            }
        }
    }

    /// An automatic name stays unlocked and carries no batch, so undoing a review leaves it in place.
    private func write(
        meetingID: Int64,
        candidate: SpeakerVoiceprintMatcher.Candidate,
        personID: String,
        score: Float,
        state: SpeakerAssignment.State,
        in transaction: SpeakerNameTransaction
    ) throws {
        try transaction.upsertSpeakerAssignment(
            SpeakerAssignment(
                meetingID: meetingID,
                route: candidate.route,
                speakerLabel: candidate.label,
                personID: personID,
                score: score,
                source: .voice,
                state: state,
                locked: false,
                batchID: nil
            )
        )
    }

    /// A voice name whose evidence is gone must not linger, while a locked or user name keeps its authority.
    private func retract(
        meetingID: Int64,
        candidate: SpeakerVoiceprintMatcher.Candidate,
        assignments: [SpeakerAssignment],
        in transaction: SpeakerNameTransaction
    ) throws {
        guard let existing = assignments.first(where: {
            $0.route == candidate.route && $0.speakerLabel == candidate.label
        }) else {
            return
        }
        guard !existing.locked, existing.source == .voice else { return }
        try transaction.deleteSpeakerAssignment(
            meetingID: meetingID,
            route: candidate.route,
            label: candidate.label
        )
    }

    /// With voice memory off the matcher may not run, so the service cannot tell
    /// whether the remaining samples still carry a name and removes it.
    private func refreshAutomaticNames(
        meetingIDs: [Int64],
        personID: String,
        in transaction: SpeakerNameTransaction
    ) throws {
        let memoryOn = settings().voiceMemoryEnabled
        for meetingID in meetingIDs {
            if memoryOn {
                try rerunMatcher(meetingID: meetingID, in: transaction)
            }
            let printed = Set(try transaction.speakerVoiceprints(meetingID: meetingID).map {
                "\($0.route.rawValue)|\($0.speakerLabel)"
            })
            for row in try transaction.speakerAssignments(meetingID: meetingID)
            where !row.locked && row.source == .voice && row.personID == personID {
                let hasPrint = printed.contains("\(row.route.rawValue)|\(row.speakerLabel)")
                if !memoryOn || !hasPrint {
                    try transaction.deleteSpeakerAssignment(
                        meetingID: meetingID,
                        route: row.route,
                        label: row.speakerLabel
                    )
                }
            }
        }
    }
}
