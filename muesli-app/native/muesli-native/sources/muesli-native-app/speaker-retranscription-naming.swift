// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Retranscription Naming
// ───────────────────────────────────────────────────────────────
import FluidAudio
import Foundation
import MuesliCore
import os

/// Rebuilds the speaker rows of a re-transcribed meeting, so a second pass over
/// the same audio keeps every name the user had already confirmed.
///
/// Re-transcription renumbers the speaker labels, so the stored rows are planned
/// against the fresh transcript instead of being merged into it.
enum SpeakerRetranscriptionNaming {
    /// The change one plan makes to the stored speaker rows.
    enum Step: Sendable, Equatable {
        case keepRows
        case replace(SpeakerRetranscriptionRemap.Plan)
        case clearNames
    }

    /// The transcript the summary reads, with the step that belongs to it.
    struct Prepared: Sendable, Equatable {
        var summaryTranscript: String
        var step: Step
    }

    /// Plans the rows on the caller's actor, which is the main actor for a
    /// re-transcription, and does only local database reads and vector math.
    /// Every route of the pass can contribute prints, because one full pass may
    /// diarize both channels and the transcript shows both sets of labels.
    static func prepare(
        meetingID: Int64,
        transcript: String,
        routes: [SpeakerRoutePrints],
        config: AppConfig,
        store: DictationStore,
        now: Date = Date()
    ) -> Prepared {
        guard routes.contains(where: { !$0.prints.isEmpty }) else {
            return Prepared(summaryTranscript: transcript, step: .keepRows)
        }
        guard !SpeakerIdentityCapture.transcriptLabels(in: transcript).isEmpty else {
            return Prepared(summaryTranscript: transcript, step: .keepRows)
        }

        do {
            let limits = SpeakerIdentityCapture.thresholds(from: config)
            let storedPrints = try store.speakerVoiceprints(meetingID: meetingID)
            let assignments = try store.speakerAssignments(meetingID: meetingID)
            let rejections = try store.speakerRejections(meetingID: meetingID)
            let people = try store.personVoiceSamples(minimumSeconds: limits.minimumTeachSeconds)
            var personNames: [String: String] = [:]
            for person in try store.peopleWithVoices() where personNames[person.personID] == nil {
                personNames[person.personID] = person.displayName
            }

            let batchID = UUID().uuidString
            let newPrints = SpeakerIdentityCapture.candidateVoiceprints(
                meetingID: meetingID,
                transcript: transcript,
                routes: routes.filter { !$0.prints.isEmpty },
                skippingLabels: [],
                batchID: batchID,
                now: now
            )

            // A pass with no usable voice, such as every line reading "Multiple
            // speakers", has nothing to remap. Replacing the rows would delete every
            // stored print, including the samples the user confirmed, so the names go
            // and the prints stay. With voice memory off the plan removes the prints.
            guard !newPrints.isEmpty || !config.speakerVoiceMemoryEnabled else {
                return Prepared(summaryTranscript: transcript, step: .clearNames)
            }

            let plan = SpeakerRetranscriptionRemap.plan(
                meetingID: meetingID,
                newPrints: newPrints,
                oldPrints: storedPrints,
                oldAssignments: assignments,
                oldRejections: rejections,
                people: people,
                thresholds: limits,
                autoNamingEnabled: config.speakerAutoNamingEnabled,
                voiceMemoryEnabled: config.speakerVoiceMemoryEnabled,
                batchID: batchID
            )

            fputs(
                "[speaker-identity] retranscription kept \(plan.keptConfirmed) confirmed, "
                    + "\(plan.confirmedToSuggestion) now suggested, \(plan.droppedConfirmed) dropped, "
                    + "\(plan.droppedRejections) rejections dropped\n",
                stderr
            )

            return Prepared(
                summaryTranscript: SpeakerNameLayer.resolve(
                    transcript: transcript,
                    names: plan.displayNames(personNames: personNames)
                ),
                step: .replace(plan)
            )
        } catch {
            fputs(
                "[speaker-identity] retranscription planning failed: \(ContentPrivacy.shared.logDescription(error))\n",
                stderr
            )
            return Prepared(summaryTranscript: transcript, step: .clearNames)
        }
    }

    /// One route is the common case of a recorded meeting, so it reads as a list
    /// of one.
    static func prepare(
        meetingID: Int64,
        transcript: String,
        routePrints: SpeakerRoutePrints?,
        config: AppConfig,
        store: DictationStore,
        now: Date = Date()
    ) -> Prepared {
        prepare(
            meetingID: meetingID,
            transcript: transcript,
            routes: routePrints.map { [$0] } ?? [],
            config: config,
            store: store,
            now: now
        )
    }

    /// Applies the plan after the new transcript is saved, so a failure here
    /// leaves the transcript in place and only loses names.
    static func apply(_ prepared: Prepared, meetingID: Int64, store: DictationStore) {
        switch prepared.step {
        case .keepRows:
            return
        case .replace(let plan):
            do {
                try store.replaceSpeakerRows(
                    meetingID: meetingID,
                    prints: plan.prints,
                    assignments: plan.assignments,
                    rejections: plan.rejections,
                    droppedPersonIDs: plan.droppedPersonIDs,
                    labelSuccessors: plan.labelSuccessors
                )
            } catch {
                fputs(
                    "[speaker-identity] retranscription replace failed: \(ContentPrivacy.shared.logDescription(error))\n",
                    stderr
                )
                try? store.clearSpeakerNames(meetingID: meetingID)
            }
        case .clearNames:
            do {
                try store.clearSpeakerNames(meetingID: meetingID)
            } catch {
                fputs(
                    "[speaker-identity] retranscription name clear failed: \(ContentPrivacy.shared.logDescription(error))\n",
                    stderr
                )
            }
        }
    }

    /// Plans the rows again from a fresh read after the transcript is saved, so a
    /// confirm, a rejection or a deleted sample made while the summary ran is honored.
    /// The summary keeps the names of the first plan.
    static func refreshAndApply(
        meetingID: Int64,
        transcript: String,
        routes: [SpeakerRoutePrints],
        config: AppConfig,
        store: DictationStore
    ) {
        let fresh = prepare(
            meetingID: meetingID,
            transcript: transcript,
            routes: routes,
            config: config,
            store: store
        )
        apply(fresh, meetingID: meetingID, store: store)
    }

    /// One route is the common case of a recorded meeting, so it reads as a list
    /// of one.
    static func refreshAndApply(
        meetingID: Int64,
        transcript: String,
        routePrints: SpeakerRoutePrints?,
        config: AppConfig,
        store: DictationStore
    ) {
        refreshAndApply(
            meetingID: meetingID,
            transcript: transcript,
            routes: routePrints.map { [$0] } ?? [],
            config: config,
            store: store
        )
    }
}

extension RecordedTranscriptDiarization {
    /// The outcome plus the raw prints behind its labels, so the caller can keep
    /// the voice evidence the transcript was built from.
    struct PrintedOutcome: Sendable {
        let outcome: Outcome
        let routePrints: SpeakerRoutePrints?
    }

    /// A recording is a single file of both channels mixed, so its prints use the
    /// mixed route exactly as an imported file does.
    static func applyCapturingPrints(
        to transcription: SpeechTranscriptionResult,
        identify: @Sendable () async throws -> (segments: [TimedSpeakerSegment], prints: [String: SpeakerPrint])
    ) async throws -> PrintedOutcome {
        let captured = OSAllocatedUnfairLock<SpeakerRoutePrints?>(initialState: nil)
        let outcome = try await apply(to: transcription) {
            let result = try await identify()
            captured.withLock {
                $0 = SpeakerRoutePrints(route: .mixed, prints: result.prints, segments: result.segments)
            }
            return result.segments
        }
        return PrintedOutcome(outcome: outcome, routePrints: captured.withLock { $0 })
    }
}
