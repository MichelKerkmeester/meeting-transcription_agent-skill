// swift-tools-version: 5.9
// ───────────────────────────────────────────────────────────────
// MODULE: Package
// ───────────────────────────────────────────────────────────────
import PackageDescription
import Foundation

// Opt-in optimized benchmark suite; unrelated tests require DEBUG-only hooks.
let cleanupEvaluationOnly = ProcessInfo.processInfo.environment["MUESLI_CLEANUP_EVALUATION_ONLY"] == "1"

let package = Package(
    name: "MuesliNative",
    platforms: [
        .macOS("14.2"),
    ],
    products: [
        .library(name: "MuesliCore", targets: ["MuesliCore"]),
        .library(name: "MuesliNativeAppCore", targets: ["MuesliNativeApp"]),
        .executable(name: "MuesliNativeApp", targets: ["MuesliNativeAppShell"]),
        .executable(name: "muesli-cli", targets: ["MuesliCLI"]),
    ],
    dependencies: [
        .package(path: "../ai-elements-swift"),
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.20"),
        .package(url: "https://github.com/ml-explore/mlx-swift-lm.git", exact: "3.32.3"),
        .package(url: "https://github.com/huggingface/swift-transformers.git", exact: "1.3.2"),
        .package(url: "https://github.com/ml-explore/mlx-swift.git", exact: "0.32.3"),
        // v0.1.7: the last release that accepts the pinned mlx-swift 0.32.3 and swift-transformers 1.3.2.
        .package(url: "https://github.com/Blaizzy/mlx-audio-swift.git", revision: "6fd938669e45412f5c35e011e7086ecd20397dbd"),
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.3.0"),
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.17.3"),
        // Fork owner: salmonumbrella; Muesli maintainers own the pin and review fork-only
        // changes against argmaxinc/WhisperKit before advancing its exact revision.
        // Producer-owned local-only model/tokenizer loading.
        .package(url: "https://github.com/salmonumbrella/WhisperKit.git", revision: "b0495d85f2e2cdc5b86ce58b0d1b814f01f2c0ca"),
        // Ghost Pepper uses this LLM.swift fork for local Qwen cleanup. Before production, replace it with upstream
        // eastriverlee/LLM.swift once explicit Qwen/ChatML template behavior is validated against our GGUF models.
        .package(url: "https://github.com/obra/LLM.swift.git", revision: "f1e1e11982dbc59662be191b8bed408dfb48e9df"),
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.9.3"),
        .package(url: "https://github.com/TelemetryDeck/SwiftSDK", from: "2.0.0"),
        .package(url: "https://github.com/MimicScribe/dtln-aec-coreml.git", from: "0.4.0-beta"),
        .package(url: "https://github.com/apple/swift-atomics.git", from: "1.2.0"),
        // Terminal view of the Agent terminal screen. Pinned to one tag so a new release cannot change how
        // a child shell draws until someone reads it.
        .package(url: "https://github.com/migueldeicaza/SwiftTerm.git", exact: "1.99.6"),
    ],
    targets: [
        // Local source patch of the pinned wrapper; reuse its existing runtime and macros.
        .target(
            name: "MuesliLLM",
            dependencies: [.product(name: "LLM", package: "LLM.swift")],
            path: "sources/muesli-llm",
            exclude: ["README.md", "generation-limit.patch"],
            resources: [.copy("LICENSE")]
        ),

        .target(
            name: "MuesliCore",
            dependencies: [.product(name: "ZIPFoundation", package: "ZIPFoundation")],
            path: "sources/muesli-core",
            exclude: ["README.md", "qwen3-asr/README.md"],
            resources: [.copy("resources/ZIPFoundation-LICENSE.txt"), .copy("resources/med-asr"), .copy("resources/skills")],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
            ]
        ),
        .target(
            name: "MuesliNativeApp",
            dependencies: [
                "MuesliCore",
                "GemmaAudioEvaluation",
                .product(name: "MLXNN", package: "mlx-swift"),
                .product(name: "AIElementsSwift", package: "ai-elements-swift"),
                .product(name: "MLX", package: "mlx-swift"),
                .product(name: "MLXLLM", package: "mlx-swift-lm"),
                .product(name: "MLXVLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
                .product(name: "MLXGuidedGeneration", package: "mlx-swift-lm"),
                .product(name: "MLXAudioSTT", package: "mlx-audio-swift"),
                .product(name: "MLXAudioCore", package: "mlx-audio-swift"),
                .product(name: "Tokenizers", package: "swift-transformers"),
                .product(name: "Hub", package: "swift-transformers"),
                .product(name: "FluidAudio", package: "FluidAudio"),
                "MuesliLLM",
                .product(name: "WhisperKit", package: "WhisperKit"),
                .product(name: "Sparkle", package: "Sparkle"),
                .product(name: "TelemetryDeck", package: "SwiftSDK"),
                .product(name: "Atomics", package: "swift-atomics"),
                .product(name: "DTLNAecCoreML", package: "dtln-aec-coreml"),
                .product(name: "DTLNAec512", package: "dtln-aec-coreml"),
                .product(name: "SwiftTerm", package: "SwiftTerm"),
                "AudioGraphExceptionBridge",
                "LocalVQEBridge",
            ],
            path: "sources/muesli-native-app",
            exclude: ["README.md"],
            resources: [.copy("resources/fonts"), .copy("resources/licenses"), .copy("resources/muesli-export-logo.png"), .copy("resources/granola-export-guide.png"), .copy("resources/recording-announcement.aiff")],
            linkerSettings: [
                .linkedLibrary("sqlite3"),
                .linkedFramework("Contacts"),
                .linkedFramework("ContactsUI"),
            ]
        ),
        // Thin executable shell: main.swift + App Intents. Kept separate from
        // the existing MuesliNativeApp module so a genuine Xcode Application
        // target (see xcodegen project used for release builds) can wrap it
        // and get App Intents metadata extraction, which only runs for real
        // Application-type targets, not SwiftPM executables or libraries.
        .executableTarget(
            name: "MuesliNativeAppShell",
            dependencies: [
                "MuesliNativeApp",
            ],
            path: "sources/muesli-native-app-shell",
            exclude: ["README.md", "app-intents/README.md"],
            swiftSettings: [
                .unsafeFlags(["-parse-as-library"]),
            ]
        ),
        .executableTarget(
            name: "MuesliCLI",
            dependencies: [
                "MuesliCore",
                "MuesliNativeApp",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "FluidAudio", package: "FluidAudio"),
                .product(name: "WhisperKit", package: "WhisperKit"),
            ],
            path: "sources/muesli-cli",
            exclude: ["README.md"],
            // The shared app runtimes add framework dependencies. Xcode app
            // packaging places them beside Resources, rather than the CLI.
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"]),
            ]
        ),
        .target(
            name: "AudioGraphExceptionBridge",
            path: "sources/audio-graph-exception-bridge",
            exclude: ["README.md"],
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedFramework("AudioToolbox"),
                .linkedFramework("AVFAudio"),
            ]
        ),
        .target(
            name: "LocalVQEBridge",
            path: "sources/local-vqe-bridge",
            exclude: ["README.md"],
            publicHeadersPath: "include"
        ),
        .target(
            name: "AudioGraphTestSupport",
            path: "tests/audio-graph-test-support",
            exclude: ["README.md"],
            publicHeadersPath: "include"
        ),
        // Native E-series audio encoder, with separate opt-in reference-parity tests.
        .target(name: "GemmaAudioEvaluation",
                dependencies: [.product(name: "MLX", package: "mlx-swift")],
                path: "sources/gemma-audio-evaluation", exclude: ["README.md"], resources: [.copy("LICENSE")]),
        .testTarget(name: "GemmaAudioEvaluationTests", dependencies: ["GemmaAudioEvaluation"],
                    path: "tests/gemma-audio-evaluation-tests", exclude: ["README.md"]),
        .testTarget(
            name: "MuesliTests",
            dependencies: ["GemmaAudioEvaluation", .product(name: "MLXNN", package: "mlx-swift"), .product(name: "AIElementsSwift", package: "ai-elements-swift"), "MuesliNativeApp", "MuesliLLM", "MuesliCore", "MuesliCLI", "AudioGraphExceptionBridge", "AudioGraphTestSupport", "LocalVQEBridge", .product(name: "ZIPFoundation", package: "ZIPFoundation")],
            path: "tests/muesli-tests",
            exclude: ["README.md"],
            sources: cleanupEvaluationOnly ? ["backend-tests.swift", "muesli-cleanup-v2-tests.swift", "quil-transformation-tests.swift", "computer-use-local-planner-benchmark-tests.swift", "cleanup-mlx-evaluation-tests.swift", "gemma-audio-end-to-end-tests.swift", "gemma-native-audio-tests.swift", "bodhan-backend-tests.swift", "bodhan-artifact-validation-tests.swift", "bodhan-lifecycle-tests.swift", "cotypist-model-comparison-tests.swift"] : nil,
            linkerSettings: [
                .linkedLibrary("sqlite3"),
            ]
        ),
    ],
    cxxLanguageStandard: .cxx17
)
