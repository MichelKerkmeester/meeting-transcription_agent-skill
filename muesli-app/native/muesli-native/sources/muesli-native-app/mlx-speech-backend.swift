// ───────────────────────────────────────────────────────────────
// MODULE: MLX Speech Backend
// ───────────────────────────────────────────────────────────────
import Foundation
import MLX
import MLXAudioCore
import MLXAudioSTT
import MuesliCore

// MARK: - 1. MLX SPEECH MODEL
enum MLXSpeechModel: String, CaseIterable, Sendable {
    case graniteSpeech41 = "ibm-granite/granite-speech-4.1-2b"
    case voxtralMini = "mzbac/voxtral-mini-3b-4bit-mixed"

    var label: String {
        switch self {
        case .graniteSpeech41: "Granite Speech 4.1"
        case .voxtralMini: "Voxtral Mini"
        }
    }

    var sizeLabel: String {
        switch self {
        case .graniteSpeech41: "~4.6 GB"
        case .voxtralMini: "~3.2 GB"
        }
    }

    var plan: ManagedASRModelPlan {
        switch self {
        case .graniteSpeech41: ManagedASRModelPlans.graniteSpeech41()
        case .voxtralMini: ManagedASRModelPlans.voxtralMini4Bit()
        }
    }

    var isDownloaded: Bool { plan.isAvailableLocally() }

    func deleteModelFiles() throws {
        let cacheDirectory = plan.cacheDirectory
        guard FileManager.default.fileExists(atPath: cacheDirectory.path) else { return }
        try FileManager.default.removeItem(at: cacheDirectory)
    }
}

// MARK: - 2. MLX SHADER LIBRARY
/// Finds the Metal shader library MLX compiles its kernels from.
///
/// MLX aborts the entire process when it cannot load its shader library, even on
/// the CPU device, and this app's build leaves the shaders out when the Metal
/// Toolchain is missing. Locating the library up front lets the backend refuse
/// cleanly before it touches MLX.
enum MLXShaderLibrary {
    private static let prepareLock = NSLock()
    nonisolated(unsafe) private static var didPrepare = false

    static func locate(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        candidates: [URL] = MLXShaderLibrary.defaultCandidates(),
        fileManager: FileManager = .default
    ) -> URL? {
        if let override = environment["MUESLI_MLX_METALLIB"] {
            let url = URL(fileURLWithPath: override)
            if fileManager.fileExists(atPath: url.path) { return url }
        }
        return candidates.first { fileManager.fileExists(atPath: $0.path) }
    }

    /// Every place a packaged app can put the pinned MLX shaders beside its
    /// executable, in the order MLX itself would search them.
    static func defaultCandidates() -> [URL] {
        var candidates: [URL] = []
        if let resources = Bundle.main.resourceURL {
            candidates.append(resources.appendingPathComponent(
                "mlx-swift_Cmlx.bundle/Contents/Resources/default.metallib"
            ))
            candidates.append(resources.appendingPathComponent(
                "mlx-swift_Cmlx.bundle/default.metallib"
            ))
        }
        if let executable = Bundle.main.executableURL {
            candidates.append(executable.deletingLastPathComponent().appendingPathComponent("mlx.metallib"))
        }
        if let resources = Bundle.main.resourceURL {
            candidates.append(resources.appendingPathComponent("default.metallib"))
        }
        // A build made without the Metal Toolchain carries no shaders, so a
        // library placed beside the downloaded models still enables the backend.
        candidates.append(userShaderLibraryURL())
        return candidates
    }

    /// The shader library a user can add without rebuilding the app.
    static func userShaderLibraryURL() -> URL {
        ManagedASRModelPlans.mlxSpeechModelsRoot().appendingPathComponent("mlx.metallib")
    }

    /// Points MLX at the located shaders once per process, before MLX creates
    /// its GPU device and reads the path.
    static func prepare() throws {
        guard let url = locate() else { throw MLXSpeechError.shaderLibraryMissing }
        prepareLock.lock()
        defer { prepareLock.unlock() }
        guard !didPrepare else { return }
        GPU.metallib = url
        didPrepare = true
    }
}

// MARK: - 3. MLX SPEECH ERROR
enum MLXSpeechError: Error, LocalizedError {
    case shaderLibraryMissing
    case notDownloaded(MLXSpeechModel)
    case notLoaded

    var errorDescription: String? {
        switch self {
        case .shaderLibraryMissing:
            return "This model needs the MLX shader library, which this build of Muesli does not include. "
                + "Rebuild with the Metal Toolchain installed, or place mlx.metallib in "
                + "\(MLXShaderLibrary.userShaderLibraryURL().deletingLastPathComponent().path)."
        case .notDownloaded(let model):
            return "\(model.label) is not downloaded yet. Download it from the Models tab first."
        case .notLoaded:
            return "The MLX speech model is not loaded. Load it before transcribing."
        }
    }
}

// MARK: - 4. MLX SPEECH TRANSCRIBER
/// Speech-to-text backend for the MLX Swift models, holding one model at a time.
actor MLXSpeechTranscriber {
    private var loaded: (model: MLXSpeechModel, granite: GraniteSpeechModel?, voxtral: VoxtralModel?)?

    /// Downloads the model if needed, then materializes it for transcription.
    func loadModels(
        _ model: MLXSpeechModel,
        progress: ((Double, String?) -> Void)? = nil,
        progressSnapshot: ModelDownloadProgressHandler? = nil
    ) async throws {
        if loaded?.model == model { return }
        try MLXShaderLibrary.prepare()

        fputs("[mlx-speech] downloading/loading \(model.rawValue)...\n", stderr)
        try await ManagedASRModelDownloader.loadValidated(
            model.plan,
            progress: progress,
            progressSnapshot: progressSnapshot
        ) { directory in
            let preparing = ModelDownloadProgress.preparing(
                modelID: model.plan.modelID,
                message: "Loading \(model.label) into MLX..."
            )
            progress?(0.95, preparing.message)
            progressSnapshot?(preparing)
            switch model {
            case .graniteSpeech41:
                let candidate = try await GraniteSpeechModel.fromModelDirectory(directory)
                self.loaded = (model, candidate, nil)
            case .voxtralMini:
                let candidate = try await VoxtralModel.fromModelDirectory(directory)
                self.loaded = (model, nil, candidate)
            }
        }

        progress?(1, nil)
        progressSnapshot?(ModelDownloadProgress.preparing(
            modelID: model.plan.modelID,
            message: "Model ready"
        ).replacing(phase: .ready, message: "Model ready"))
        fputs("[mlx-speech] \(model.label) ready\n", stderr)
    }

    /// Transcribes a WAV file. `language` is an optional ISO code; nil keeps
    /// automatic language detection on the multilingual Voxtral model.
    func transcribe(url: URL, model: MLXSpeechModel, language: String?) async throws -> SpeechTranscriptionResult {
        if loaded?.model != model { try await loadModels(model) }
        guard let loaded else { throw MLXSpeechError.notLoaded }

        let (_, audio) = try loadAudioArray(from: url, sampleRate: 16000)
        let text: String
        if let granite = loaded.granite {
            text = granite.generate(audio: audio, punctuate: true).text
        } else if let voxtral = loaded.voxtral {
            text = voxtral.generate(
                audio: audio,
                generationParameters: STTGenerateParameters(maxTokens: 1024, language: language)
            ).text
        } else {
            throw MLXSpeechError.notLoaded
        }
        return SpeechTranscriptionResult(
            text: text.trimmingCharacters(in: .whitespacesAndNewlines),
            segments: []
        )
    }

    func shutdown() {
        loaded = nil
    }
}
