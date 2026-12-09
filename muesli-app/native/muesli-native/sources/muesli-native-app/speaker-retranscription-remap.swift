// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Retranscription Remap
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import Foundation
import MuesliCore

// MARK: - 2. SPEAKER RETRANSCRIPTION REMAP
/// Rebuilds a meeting's speaker rows after a re-transcription renumbers its labels.
enum SpeakerRetranscriptionRemap {

    // MARK: - 3. PLAN
    struct Plan: Sendable, Equatable {
        var prints: [SpeakerVoiceprint] = []
        var assignments: [SpeakerAssignment] = []
        var rejections: [SpeakerRejection] = []
        var keptConfirmed = 0
        var confirmedToSuggestion = 0
        var droppedConfirmed = 0
        var droppedRejections = 0
        var droppedPersonIDs: [String] = []
        var labelSuccessors: [String: String] = [:]

        /// Applied rows only, the same rule the name layer reads.
        func displayNames(personNames: [String: String]) -> [String: String] {
            var names: [String: String] = [:]
            for assignment in assignments where assignment.state == .applied {
                guard let name = personNames[assignment.personID], !name.isEmpty else { continue }
                names[assignment.speakerLabel] = name
            }
            return names
        }
    }

    // MARK: - 4. REMAP
    /// Derives the rows a meeting carries after a re-transcription from the voices of
    /// the new pass, never from the labels the old pass happened to use.
    ///
    /// Diarization numbers labels by what it hears, so after a new pass a label can
    /// hold a different voice than it did before. Each rule below follows from that:
    ///
    /// - Candidates are the new prints, first print per label, reserved labels
    ///   skipped, because a label names one voice.
    /// - A rejection follows its voice. It means "this voice is not this person", and
    ///   after renumbering the old label may hold someone else, so the rejection moves
    ///   to every label whose print matches the rejected voice at or above the
    ///   automatic floor, and is dropped and counted when none does. Keeping the old
    ///   label instead would let the very person the user rejected be named again,
    ///   which is the likeliest regression because a rejection follows a wrong name.
    /// - One identity pass over the new candidates gives each label its person. The
    ///   matcher gives each person one label, so no row lands on a label whose print
    ///   matches a different person better.
    /// - A confirmed person keeps a user row where their voice still leads, becomes a
    ///   suggestion where it only clears the suggest floor, and is dropped and counted
    ///   where neither holds.
    /// - A print is written for a label kept for a person this meeting already taught,
    ///   so a fresh automatic match never turns into teaching evidence. A sample the
    ///   user deleted is not rewritten, so it stays deleted.
    /// - Only this meeting's rows are replaced; a person's samples from other meetings
    ///   are the evidence this pass reads and are left untouched.
    /// - A dropped confirmed person is also listed by id, so the meeting can show
    ///   it without matching rows back to the old pass.
    /// - Each old label names the new label that carries its person, so a merge
    ///   journal can follow a person across the renumbering.
    static func plan(
        meetingID: Int64,
        newPrints: [SpeakerVoiceprint],
        oldPrints: [SpeakerVoiceprint],
        oldAssignments: [SpeakerAssignment],
        oldRejections: [String: Set<String>],
        people: [SpeakerVoiceprintMatcher.PersonSamples],
        thresholds: SpeakerVoiceprintMatcher.Thresholds,
        autoNamingEnabled: Bool,
        voiceMemoryEnabled: Bool,
        batchID: String
    ) -> Plan {
        var plan = Plan()
        let candidates = candidates(from: newPrints)

        let carry = carriedRejections(
            oldPrints: oldPrints,
            oldRejections: oldRejections,
            candidates: candidates,
            thresholds: thresholds
        )
        plan.droppedRejections = carry.dropped

        let outcomes = SpeakerVoiceprintMatcher.match(
            candidates: candidates,
            people: people,
            rejectedPersonIDsByLabel: carry.people,
            lockedLabels: [],
            thresholds: thresholds,
            autoNamingEnabled: true
        )

        let confirmedPeople = Set(
            oldAssignments
                .filter { $0.locked || $0.source == .user }
                .map { $0.personID }
        )
        let taughtPeople = Set(
            oldPrints
                .filter { $0.confirmed }
                .compactMap { $0.personID }
        )

        var keptLabels: [String: String] = [:]
        var keptPeople: Set<String> = []
        var suggestedPeople: Set<String> = []

        for candidate in candidates {
            guard let outcome = outcomes[candidate.label] else { continue }
            switch outcome {
            case .auto(let personID, let score):
                if confirmedPeople.contains(personID) {
                    plan.assignments.append(
                        SpeakerAssignment(
                            meetingID: meetingID,
                            route: candidate.route,
                            speakerLabel: candidate.label,
                            personID: personID,
                            score: nil,
                            source: .user,
                            state: .applied,
                            locked: true,
                            batchID: nil
                        )
                    )
                    plan.keptConfirmed += 1
                    keptLabels[candidate.label] = personID
                    keptPeople.insert(personID)
                    continue
                }
                guard voiceMemoryEnabled else { continue }
                plan.assignments.append(
                    SpeakerAssignment(
                        meetingID: meetingID,
                        route: candidate.route,
                        speakerLabel: candidate.label,
                        personID: personID,
                        score: score,
                        source: .voice,
                        state: autoNamingEnabled ? .applied : .suggested,
                        locked: false,
                        batchID: batchID
                    )
                )
            case .suggest(let personID, let score):
                if confirmedPeople.contains(personID) {
                    plan.assignments.append(
                        suggestion(
                            meetingID: meetingID,
                            route: candidate.route,
                            label: candidate.label,
                            personID: personID,
                            score: score,
                            batchID: batchID
                        )
                    )
                    plan.confirmedToSuggestion += 1
                    suggestedPeople.insert(personID)
                    continue
                }
                guard voiceMemoryEnabled else { continue }
                plan.assignments.append(
                    suggestion(
                        meetingID: meetingID,
                        route: candidate.route,
                        label: candidate.label,
                        personID: personID,
                        score: score,
                        batchID: batchID
                    )
                )
            case .none:
                continue
            }
        }

        let dropped = confirmedPeople.filter { !keptPeople.contains($0) && !suggestedPeople.contains($0) }
        plan.droppedConfirmed = dropped.count
        plan.droppedPersonIDs = dropped.sorted()

        // With voice memory off the meeting keeps no prints.
        // A print left on an old label could later teach one person's voice as
        // another once the labels move.
        if voiceMemoryEnabled {
            plan.prints = writtenPrints(
                newPrints: newPrints,
                keptLabels: keptLabels,
                taughtPeople: taughtPeople,
                batchID: batchID
            )
        } else {
            plan.prints = []
        }

        plan.rejections = rejectionRows(carried: carry.people, candidates: candidates)
        plan.labelSuccessors = labelSuccessors(
            newAssignments: plan.assignments,
            oldAssignments: oldAssignments,
            oldPrints: oldPrints,
            candidates: candidates,
            thresholds: thresholds
        )
        return plan
    }

    // MARK: - 5. CANDIDATES AND VOICES
    private struct RejectionCarry {
        var people: [String: Set<String>] = [:]
        var dropped = 0
    }

    /// The unstored prints a transcript shows, one per visible label, in the order the
    /// new pass produced them.
    private static func candidates(
        from prints: [SpeakerVoiceprint]
    ) -> [SpeakerVoiceprintMatcher.Candidate] {
        var seen: Set<String> = []
        var candidates: [SpeakerVoiceprintMatcher.Candidate] = []
        for print in prints {
            let label = print.speakerLabel
            guard !SpeakerVoiceprintMatcher.reservedLabels.contains(label) else { continue }
            guard seen.insert(label).inserted else { continue }
            candidates.append(
                SpeakerVoiceprintMatcher.Candidate(
                    label: label,
                    route: print.route,
                    embedding: print.embedding,
                    modelKey: print.modelKey,
                    speechSeconds: print.speechSeconds
                )
            )
        }
        return candidates
    }

    /// A rejection belongs to the voice that carries it, so it moves to every new label
    /// whose print still holds that voice at the automatic floor, and is dropped and
    /// counted when none does.
    private static func carriedRejections(
        oldPrints: [SpeakerVoiceprint],
        oldRejections: [String: Set<String>],
        candidates: [SpeakerVoiceprintMatcher.Candidate],
        thresholds: SpeakerVoiceprintMatcher.Thresholds
    ) -> RejectionCarry {
        var carry = RejectionCarry()
        for label in oldRejections.keys.sorted() {
            guard let rejected = oldRejections[label], !rejected.isEmpty else { continue }

            // A label with no print or with a print per route holds no single voice.
            // Such a rejection cannot follow a voice.
            let sources = oldPrints.filter { $0.speakerLabel == label }
            guard sources.count == 1, let source = sources.first else {
                carry.dropped += rejected.count
                continue
            }
            let targets = voiceTargets(of: source, among: candidates, thresholds: thresholds)
            guard !targets.isEmpty else {
                carry.dropped += rejected.count
                continue
            }
            for target in targets {
                carry.people[target, default: []].formUnion(rejected)
            }
        }
        return carry
    }

    /// Every label whose voice still matches a rejected print at the automatic floor.
    /// A rejection only blocks a name, so carrying it to each such label is the safe side.
    private static func voiceTargets(
        of source: SpeakerVoiceprint,
        among candidates: [SpeakerVoiceprintMatcher.Candidate],
        thresholds: SpeakerVoiceprintMatcher.Thresholds
    ) -> [String] {
        var labels: [String] = []
        for candidate in candidates {
            guard candidate.modelKey == source.modelKey else { continue }
            guard candidate.embedding.count == source.embedding.count else { continue }
            guard let similarity = SpeakerVoiceprintMatcher.cosineSimilarity(
                source.embedding,
                candidate.embedding
            ) else { continue }
            if similarity >= thresholds.autoSimilarity {
                labels.append(candidate.label)
            }
        }
        return labels.sorted()
    }

    // MARK: - 6. ROW BUILDERS
    private static func suggestion(
        meetingID: Int64,
        route: SpeakerAudioRoute,
        label: String,
        personID: String,
        score: Float,
        batchID: String
    ) -> SpeakerAssignment {
        SpeakerAssignment(
            meetingID: meetingID,
            route: route,
            speakerLabel: label,
            personID: personID,
            score: score,
            source: .voice,
            state: .suggested,
            locked: false,
            batchID: batchID
        )
    }

    /// A label kept for a person this meeting taught keeps its teaching sample under
    /// the new vector. Every other print is fresh evidence for review, so it carries
    /// no person and the batch that produced it.
    private static func writtenPrints(
        newPrints: [SpeakerVoiceprint],
        keptLabels: [String: String],
        taughtPeople: Set<String>,
        batchID: String
    ) -> [SpeakerVoiceprint] {
        var written: Set<String> = []
        var prints: [SpeakerVoiceprint] = []
        for print in newPrints {
            guard written.insert(print.speakerLabel).inserted else { continue }
            var row = print
            if let personID = keptLabels[print.speakerLabel] {
                guard taughtPeople.contains(personID) else { continue }
                row.personID = personID
                row.confirmed = true
                row.batchID = nil
            } else {
                row.personID = nil
                row.confirmed = false
                row.batchID = batchID
            }
            prints.append(row)
        }
        return prints
    }

    /// The store keys a rejection by its label, so the route comes from the candidate
    /// that label now describes.
    private static func rejectionRows(
        carried: [String: Set<String>],
        candidates: [SpeakerVoiceprintMatcher.Candidate]
    ) -> [SpeakerRejection] {
        var routes: [String: SpeakerAudioRoute] = [:]
        for candidate in candidates where routes[candidate.label] == nil {
            routes[candidate.label] = candidate.route
        }

        var rows: [SpeakerRejection] = []
        for label in carried.keys.sorted() {
            guard let route = routes[label] else { continue }
            for personID in (carried[label] ?? []).sorted() {
                rows.append(
                    SpeakerRejection(route: route, speakerLabel: label, personID: personID)
                )
            }
        }
        return rows
    }

    // MARK: - 7. LABEL SUCCESSORS
    /// The new label that carries on each old label, so a merge made before the re-transcription can still be
    /// undone. An old label is followed only when its print still holds the new voice at the suggest floor, so a
    /// journal key never moves onto another voice that now carries the same person. When several old labels
    /// qualify, the closest one is followed. A label with no comparable print is never followed.
    private static func labelSuccessors(newAssignments: [SpeakerAssignment], oldAssignments: [SpeakerAssignment],
                                        oldPrints: [SpeakerVoiceprint],
                                        candidates: [SpeakerVoiceprintMatcher.Candidate],
                                        thresholds: SpeakerVoiceprintMatcher.Thresholds) -> [String: String] {
        var newVoices: [String: SpeakerVoiceprintMatcher.Candidate] = [:]
        for candidate in candidates where newVoices[candidate.label] == nil { newVoices[candidate.label] = candidate }
        var successors: [String: String] = [:]
        for row in newAssignments.sorted(by: { $0.speakerLabel < $1.speakerLabel }) {
            guard let voice = newVoices[row.speakerLabel] else { continue }
            let oldLabels = Set(oldAssignments.filter { $0.personID == row.personID }.map { $0.speakerLabel })
                .filter { successors[$0] == nil }.sorted()
            var chosen: String?
            var chosenScore: Float = -2
            for label in oldLabels {
                let best = oldPrints
                    .filter { $0.speakerLabel == label && $0.modelKey == voice.modelKey && $0.embedding.count == voice.embedding.count }
                    .compactMap { SpeakerVoiceprintMatcher.cosineSimilarity($0.embedding, voice.embedding) }
                    .max()
                guard let score = best, score >= thresholds.suggestSimilarity else { continue }
                if chosen == nil || score > chosenScore { chosen = label; chosenScore = score }
            }
            if let chosen { successors[chosen] = row.speakerLabel }
        }
        return successors
    }
}
