// ───────────────────────────────────────────────────────────────
// MODULE: MLX Speech Backend Tests
// ───────────────────────────────────────────────────────────────
import Foundation
@testable import MuesliCore
import Testing
@testable import MuesliNativeApp

@Suite("MLX speech backend")
struct MLXSpeechBackendTests {
    @Test("plans keep the pinned repositories and cache folders")
    func plansNameTheRequiredFiles() throws {
        let modelsRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("mlx-speech-plans-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: modelsRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: modelsRoot) }

        let granite = ManagedASRModelPlans.graniteSpeech41(modelsRoot: modelsRoot)
        #expect(granite.repository == "ibm-granite/granite-speech-4.1-2b")
        #expect(granite.cacheDirectory.lastPathComponent == "granite-speech-4.1-2b")
        #expect(!granite.isAvailableLocally())

        let voxtral = ManagedASRModelPlans.voxtralMini4Bit(modelsRoot: modelsRoot)
        #expect(voxtral.repository == "mzbac/voxtral-mini-3b-4bit-mixed")
        #expect(voxtral.cacheDirectory.lastPathComponent == "voxtral-mini-3b-4bit-mixed")
        #expect(!voxtral.isAvailableLocally())
    }

    @Test("the environment override selects the shader library")
    func shaderLibraryFromEnvironment() throws {
        let file = try temporaryLibraryFile()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

        let located = MLXShaderLibrary.locate(
            environment: ["MUESLI_MLX_METALLIB": file.path],
            candidates: []
        )
        #expect(located?.path == file.path)
    }

    @Test("candidates supply the library when the environment has no override")
    func shaderLibraryFallsBackToCandidates() throws {
        let file = try temporaryLibraryFile()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }

        let missing = file.deletingLastPathComponent().appendingPathComponent("missing.metallib")
        let located = MLXShaderLibrary.locate(environment: [:], candidates: [missing, file])
        #expect(located?.path == file.path)
    }

    @Test("a missing library refuses instead of loading MLX")
    func shaderLibraryMissingIsNil() {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("mlx-speech-missing-\(UUID().uuidString)/default.metallib", isDirectory: false)

        #expect(MLXShaderLibrary.locate(environment: [:], candidates: [missing]) == nil)
        #expect(MLXSpeechError.shaderLibraryMissing.errorDescription?.contains("Metal Toolchain") == true)
    }

    @Test("the user shader library sits beside the models and is the last candidate")
    func userShaderLibraryIsLastCandidate() {
        let user = MLXShaderLibrary.userShaderLibraryURL()
        #expect(user.lastPathComponent == "mlx.metallib")
        #expect(user.deletingLastPathComponent().path == ManagedASRModelPlans.mlxSpeechModelsRoot().path)
        #expect(MLXShaderLibrary.defaultCandidates().last?.path == user.path)
        #expect(MLXSpeechError.shaderLibraryMissing.errorDescription?.contains(user.deletingLastPathComponent().path) == true)
    }

    @Test("model metadata names each checkpoint")
    func modelMetadata() {
        for model in MLXSpeechModel.allCases {
            #expect(!model.label.isEmpty)
            #expect(!model.sizeLabel.isEmpty)
            #expect(model.rawValue == model.plan.repository)
        }
        #expect(MLXSpeechModel.graniteSpeech41.label == "Granite Speech 4.1")
        #expect(MLXSpeechModel.voxtralMini.label == "Voxtral Mini")
    }

    /// Writes a stand-in shader library into a fresh directory, so the missing
    /// sibling path a test builds beside it can never exist.
    private func temporaryLibraryFile() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("mlx-speech-shaders-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("default.metallib")
        try Data().write(to: file)
        return file
    }
}
