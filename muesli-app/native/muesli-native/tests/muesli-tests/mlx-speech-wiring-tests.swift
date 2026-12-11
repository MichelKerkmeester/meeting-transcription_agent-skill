// ───────────────────────────────────────────────────────────────
// MODULE: MLX Speech Wiring Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

@Suite("MLX speech wiring")
struct MLXSpeechWiringTests {
    @Test("catalog lists both MLX speech models")
    func catalogListsBothModels() {
        let catalog = BackendOption.catalog(appleSpeechAvailable: false)
        #expect(catalog.all.contains(.graniteSpeech41))
        #expect(catalog.all.contains(.voxtralMini))
    }

    @Test("both models support meeting transcription and are not installed here")
    func bothSupportMeetings() {
        #expect(BackendOption.graniteSpeech41.supportsMeetingTranscription)
        #expect(BackendOption.voxtralMini.supportsMeetingTranscription)
        // These checkpoints are several gigabytes, so a developer machine could
        // hold them; assert the absent state only when the cache folder is absent.
        if !FileManager.default.fileExists(atPath: MLXSpeechModel.graniteSpeech41.plan.cacheDirectory.path) {
            #expect(!BackendOption.graniteSpeech41.isDownloaded)
        }
        if !FileManager.default.fileExists(atPath: MLXSpeechModel.voxtralMini.plan.cacheDirectory.path) {
            #expect(!BackendOption.voxtralMini.isDownloaded)
        }
    }

    @Test("native file models map to their backends")
    func nativeFileModelsMapToBackends() {
        #expect(NativeFileTranscriptionModel(rawValue: "granite-speech-4.1")?.backend == .graniteSpeech41)
        #expect(NativeFileTranscriptionModel(rawValue: "voxtral-mini")?.backend == .voxtralMini)
    }

    @Test("runtime routes the MLX speech backend")
    func runtimeRoutesTheBackend() {
        #expect(TranscriptionCoordinator.explicitlyRoutedBackendIdentifiers.contains("mlx-speech"))
    }
}
