// ───────────────────────────────────────────────────────────────
// MODULE: Native Recording Diarizer
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// The speaker model could not be used for a review.
public enum NativeRecordingDiarizerError: LocalizedError, Equatable {
    case modelNotCached

    public var errorDescription: String? {
        "The speaker model is not on this Mac and a download was not allowed."
    }
}

/// The speaker model as a plain function, so the command line can review kept recordings without
/// seeing the coordinator or any diarizer type. It returns the same time ranges and voice prints
/// the app's own review gets.
public enum NativeRecordingDiarizer {
    /// True when every file of the speaker model is already on disk, so a run needs no download.
    public static func modelsAreCached() -> Bool {
        DiarizerModelCacheState.resolve() == .complete
    }

    /// One coordinator for the whole run: the model loads on the first recording and stays loaded.
    /// The model is fetched over the network when it is missing, so the function refuses unless the
    /// caller allowed that: no caller can start a download by accident.
    public static func makeDiarize(
        allowDownload: Bool,
        cacheComplete: @escaping @Sendable () -> Bool = { NativeRecordingDiarizer.modelsAreCached() }
    ) -> @Sendable (URL) async throws -> SpeakerBackfillDiarization {
        let coordinator = TranscriptionCoordinator()
        return { url in
            if !allowDownload && !cacheComplete() { throw NativeRecordingDiarizerError.modelNotCached }
            await coordinator.preloadDiarizer(trigger: .retranscription)
            let result = try await coordinator.diarizeRecordedAudioWithPrints(at: url)
            let segments = result.segments.map { segment in
                (speakerID: segment.speakerId, start: Double(segment.startTimeSeconds), end: Double(segment.endTimeSeconds))
            }
            return (segments: segments, prints: result.prints)
        }
    }
}
