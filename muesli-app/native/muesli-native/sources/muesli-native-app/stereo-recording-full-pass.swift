// ───────────────────────────────────────────────────────────────
// MODULE: Stereo Recording Full Pass
// ───────────────────────────────────────────────────────────────
// MARK: - 1. IMPORTS
import AVFoundation
import FluidAudio
import Foundation
import MuesliCore

// MARK: - 2. STEREO RECORDING FULL PASS
/// A saved two-channel recording keeps the sides apart, so each channel is
/// transcribed on its own and the full pass labels a line local or remote exactly
/// as the live transcript does, instead of diarizing one mixed track.
enum StereoRecordingFullPass {
    /// Channel 0 of a saved capture is the microphone, the local side.
    static let microphoneChannel = 0
    /// Channel 1 of a saved capture is the system audio, the remote side.
    static let systemChannel = 1

    struct Outcome: Sendable {
        let transcript: String
        let routes: [SpeakerRoutePrints]
        let warning: String?
    }

    // MARK: - 3. FULL PASS
    static func run(
        transcribe: @Sendable (Int) async throws -> SpeechTranscriptionResult,
        diarize: @Sendable (Int) async throws -> (segments: [TimedSpeakerSegment], prints: [String: SpeakerPrint]),
        diarizeMicrophone: Bool,
        meetingStart: Date
    ) async throws -> Outcome {
        let microphone = try await transcribe(microphoneChannel)
        try Task.checkCancellation()
        let system = try await transcribe(systemChannel)
        try Task.checkCancellation()

        let systemDiarization = try await optionalDiarization(of: systemChannel, using: diarize)
        // The room's own voices split the microphone channel the way a live
        // meeting splits it; a failure there keeps the single "You" label and
        // adds no warning, because only the far side reads as an unnamed speaker.
        var microphoneDiarization: (segments: [TimedSpeakerSegment], prints: [String: SpeakerPrint])?
        if diarizeMicrophone {
            microphoneDiarization = try await optionalDiarization(of: microphoneChannel, using: diarize)
        }

        let inputs = TranscriptReconciler.reconcile(
            micTurns: microphone.segments,
            systemSegments: system.segments,
            diarizationSegments: systemDiarization?.segments,
            micDiarizationSegments: microphoneDiarization?.segments
        )
        let transcript = TranscriptFormatter.merge(
            micSegments: inputs.micSegments,
            systemSegments: inputs.systemSegments,
            diarizationSegments: inputs.diarizationSegments,
            micDiarizationSegments: inputs.micDiarizationSegments,
            meetingStart: meetingStart
        ).trimmingCharacters(in: .whitespacesAndNewlines)

        // Prints follow the segments the formatter kept, so a saved route only
        // carries labels its own transcript shows.
        var routes: [SpeakerRoutePrints] = []
        if let systemDiarization {
            routes.append(SpeakerRoutePrints(
                route: .system,
                prints: systemDiarization.prints,
                segments: inputs.diarizationSegments ?? []
            ))
        }
        if let microphoneDiarization {
            routes.append(SpeakerRoutePrints(
                route: .microphone,
                prints: microphoneDiarization.prints,
                segments: inputs.micDiarizationSegments ?? []
            ))
        }

        return Outcome(
            transcript: transcript,
            routes: routes,
            warning: systemDiarization == nil
                ? "Speaker identification failed. Transcription continued without speaker labels."
                : nil
        )
    }

    // MARK: - 4. CHANNEL COUNT
    /// The sides a saved capture actually holds; a file that cannot be opened
    /// reads as one channel so the caller still transcribes it.
    static func channelCount(of url: URL) -> Int {
        Int((try? AVAudioFile(forReading: url))?.fileFormat.channelCount ?? 1)
    }

    // MARK: - 5. OPTIONAL DIARIZATION
    /// Speaker identification enriches a successful transcription; it must not
    /// prevent one. Cancellation is never treated as a failed identification.
    private static func optionalDiarization(
        of channel: Int,
        using diarize: @Sendable (Int) async throws -> (segments: [TimedSpeakerSegment], prints: [String: SpeakerPrint])
    ) async throws -> (segments: [TimedSpeakerSegment], prints: [String: SpeakerPrint])? {
        do {
            return try await diarize(channel)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // Backends may report cancellation as an ordinary model or network error.
            try Task.checkCancellation()
            let reason = ContentPrivacy.shared.logDescription(error)
            fputs("[stereo-recording] speaker identification unavailable on channel \(channel): \(reason)\n", stderr)
            return nil
        }
    }
}
