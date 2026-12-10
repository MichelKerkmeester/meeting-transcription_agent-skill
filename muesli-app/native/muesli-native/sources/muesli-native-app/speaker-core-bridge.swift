// ───────────────────────────────────────────────────────────────
// MODULE: Speaker Core Bridge
// ───────────────────────────────────────────────────────────────
import Foundation
import MuesliCore

/// The speaker services live in core, where the CLI shares them, and know only
/// the settings they read. These initializers let app code keep passing its
/// own configuration.
extension SpeakerIdentitySettings {
    init(config: AppConfig) {
        self.init(
            voiceMemoryEnabled: config.speakerVoiceMemoryEnabled,
            autoNamingEnabled: config.speakerAutoNamingEnabled,
            thresholds: SpeakerIdentityCapture.thresholds(from: config)
        )
    }
}

extension SpeakerAssignmentService {
    convenience init(store: DictationStore, config: @escaping () -> AppConfig) {
        self.init(store: store, settings: { SpeakerIdentitySettings(config: config()) })
    }
}

extension SpeakerBackfillService {
    convenience init(
        store: DictationStore,
        config: @escaping () -> AppConfig,
        diarize: @escaping @Sendable (URL) async throws -> SpeakerBackfillDiarization,
        fileExists: @escaping (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) {
        self.init(
            store: store,
            settings: { SpeakerIdentitySettings(config: config()) },
            diarize: diarize,
            fileExists: fileExists
        )
    }
}
