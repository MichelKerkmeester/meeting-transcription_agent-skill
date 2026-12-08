---
title: "muesli-native: Swift Package for the App and the CLI"
description: "Swift package root that declares the native macOS app, the command line tool, the C bridges and the test targets."
trigger_phrases:
  - "muesli-native package layout"
  - "swift package targets"
  - "native app and cli build"
  - "package manifest targets"
version: 1.0.0.0
---

# muesli-native: Swift Package for the App and the CLI

---

## 1. OVERVIEW

`muesli-native/` is the Swift package named `MuesliNative`. `Package.swift` sets `.macOS("14.2")` and `cxxLanguageStandard: .cxx17`. It declares the library products `MuesliCore` and `MuesliNativeAppCore` and the executable products `MuesliNativeApp` and `muesli-cli`.

`sources/` holds the target sources. `tests/` holds the test targets. `local-vqe/` holds the LocalVQE model folder. Each Swift target names its source folder with `path:`, so a file outside a target folder is not compiled by that target.

---

## 2. PACKAGE TOPOLOGY

| Target | Folder | Role |
|---|---|---|
| `MuesliCore` | `sources/muesli-core` | Library target with the stores, the paths and the model manifests. |
| `MuesliNativeApp` | `sources/muesli-native-app` | Library target with the app views, controllers and engines. |
| `MuesliNativeAppShell` | `sources/muesli-native-app-shell` | Executable target with the `@main` entry. |
| `MuesliCLI` | `sources/muesli-cli` | Executable target for `muesli-cli`. |
| `MuesliLLM` | `sources/muesli-llm` | Target over the `LLM` product of a pinned package. |
| `GemmaAudioEvaluation` | `sources/gemma-audio-evaluation` | Audio encoder target that depends on `MLX`. |
| `AudioGraphExceptionBridge` | `sources/audio-graph-exception-bridge` | Objective-C target that links `AudioToolbox` and `AVFAudio`. |
| `LocalVQEBridge` | `sources/local-vqe-bridge` | C target with `publicHeadersPath` set to `include`. |
| `AudioGraphTestSupport` | `tests/audio-graph-test-support` | Objective-C support target under `tests/`. |
| `GemmaAudioEvaluationTests` | `tests/gemma-audio-evaluation-tests` | Test target for `GemmaAudioEvaluation`. |
| `MuesliTests` | `tests/muesli-tests` | Test target that depends on `MuesliNativeApp`, `MuesliCore`, `MuesliCLI`, `MuesliLLM`, `GemmaAudioEvaluation`, `AudioGraphExceptionBridge`, `AudioGraphTestSupport` and `LocalVQEBridge`. |

Arrows below come from the `dependencies:` arrays in `Package.swift`:

```text
MuesliNativeAppShell ──▶ MuesliNativeApp
MuesliNativeApp      ──▶ MuesliCore
MuesliNativeApp      ──▶ MuesliLLM
MuesliNativeApp      ──▶ GemmaAudioEvaluation
MuesliNativeApp      ──▶ AudioGraphExceptionBridge
MuesliNativeApp      ──▶ LocalVQEBridge
MuesliCLI            ──▶ MuesliCore
MuesliCLI            ──▶ MuesliNativeApp
MuesliTests          ──▶ MuesliNativeApp
MuesliTests          ──▶ MuesliCore
MuesliTests          ──▶ MuesliCLI
MuesliTests          ──▶ AudioGraphTestSupport
MuesliTests          ──▶ MuesliLLM
MuesliTests          ──▶ GemmaAudioEvaluation
MuesliTests          ──▶ AudioGraphExceptionBridge
MuesliTests          ──▶ LocalVQEBridge
GemmaAudioEvaluationTests ──▶ GemmaAudioEvaluation
```

`MuesliCore`, `MuesliNativeApp` and `MuesliTests` link `sqlite3`. `MuesliNativeApp` also links `Contacts` and `ContactsUI`.

`Package.swift` reads `MUESLI_CLEANUP_EVALUATION_ONLY` at load time. When the value is `1`, `MuesliTests` builds the explicit `sources:` list written in the manifest.

---

## 3. DIRECTORY TREE

```text
muesli-native/
+-- Package.swift                  # Products, targets, paths and dependencies
+-- Package.resolved               # Resolved pins for remote packages
+-- local-vqe/                     # LocalVQE model folder
|   `-- models/
+-- sources/
|   +-- audio-graph-exception-bridge/  # Objective-C audio graph bridge
|   +-- gemma-audio-evaluation/        # Gemma audio encoder target
|   +-- local-vqe-bridge/              # C bridge over the LocalVQE library
|   +-- muesli-cli/                    # MuesliCLI executable target
|   +-- muesli-core/                   # MuesliCore library target
|   |   `-- qwen3-asr/                 # Qwen3 ASR sources inside MuesliCore
|   +-- muesli-llm/                    # MuesliLLM target over the LLM product
|   +-- muesli-native-app/             # MuesliNativeApp library target
|   `-- muesli-native-app-shell/       # MuesliNativeAppShell executable target
|       `-- app-intents/               # App Intents sources
`-- tests/
    +-- audio-graph-test-support/      # AudioGraphTestSupport target
    +-- gemma-audio-evaluation-tests/  # GemmaAudioEvaluationTests target
    `-- muesli-tests/                  # MuesliTests target
```

---

## 4. KEY FILES

| File | Responsibility |
|---|---|
| `Package.swift` | Declares the products, targets, folders, dependencies, resources and linker settings. |
| `Package.resolved` | Holds the resolved revision and version of each remote package pin. |
| `sources/muesli-native-app-shell/main.swift` | `@main` enum `MuesliMain` that calls `MuesliAppEntry.run()`. |
| `sources/muesli-native-app/app-entry.swift` | `MuesliAppEntry` with the `run()` startup call. |
| `sources/muesli-core/muesli-paths.swift` | `MuesliPaths` support and database URLs, plus the `MuesliNotifications` change posting. |
| `sources/muesli-cli/muesli-cli.swift` | `@main` `MuesliCLI` command, its subcommand list and the JSON success and failure envelopes. |
| `sources/gemma-audio-evaluation/gemma-audio-encoder.swift` | `GemmaAudioEncoder` with its `Configuration` validation and weight checks. |
| `sources/audio-graph-exception-bridge/AudioGraphExceptionBridge.m` | Wraps `AVAudioEngine` input taps, prepare, start and stop calls in `@try` blocks and returns `NSError`. |
| `sources/local-vqe-bridge/LocalVQEBridge.c` | Opens the LocalVQE library with `dlopen` and resolves each entry point with `dlsym`. |

---

## 5. BOUNDARIES

| Boundary | Rule |
|---|---|
| Shell imports | `sources/muesli-native-app-shell/main.swift` imports `MuesliNativeApp` only. |
| CLI imports | `sources/muesli-cli/muesli-cli.swift` imports `ArgumentParser`, `Foundation` and `MuesliCore`. |
| C headers | `AudioGraphExceptionBridge` and `LocalVQEBridge` publish their headers through `include`. |
| Exceptions | `sources/audio-graph-exception-bridge/AudioGraphExceptionBridge.m` catches `NSException` per call and reports an `NSError` in the `MuesliAudioGraph` domain. |
| Runtime loading | `sources/local-vqe-bridge/LocalVQEBridge.c` resolves the LocalVQE symbols at runtime and stops context creation when a symbol is missing. |
| Executable settings | `MuesliNativeAppShell` sets `-parse-as-library`. `MuesliCLI` adds an rpath to `@executable_path/../Frameworks`. |
| Resources | `MuesliCore` copies `resources/med-asr` and `resources/skills`. `MuesliNativeApp` copies `resources/fonts` and `resources/licenses`. |

---

## 6. ENTRYPOINTS

```text
╭────────────────────────────────────────╮
│ sources/muesli-native-app-shell/       │
│ main.swift                             │
│ MuesliMain.main()                      │
╰───────────────────┬────────────────────╯
                    ▼
╭────────────────────────────────────────╮
│ sources/muesli-native-app/             │
│ app-entry.swift                        │
│ MuesliAppEntry.run()                   │
╰────────────────────────────────────────╯
```

| Entrypoint | Kind | Where |
|---|---|---|
| `MuesliMain` | `@main` enum | `sources/muesli-native-app-shell/main.swift`, calls `MuesliAppEntry.run()`. |
| `MuesliAppEntry` | public enum | `sources/muesli-native-app/app-entry.swift`, holds `run()`. |
| `MuesliCLI` | `AsyncParsableCommand` | `sources/muesli-cli/muesli-cli.swift`, `commandName` is `muesli-cli`. |
| `SpecCommand`, `InfoCommand`, `ModelTermsCommand`, `TranscribeCommand`, `MeetingsCommand`, `DictationsCommand`, `TimeTurnerCommand`, `HistoryCommand`, `SkillsCommand` and `CapturesCommand` | subcommands | Listed in the `configuration` of `MuesliCLI`. |
| `GemmaAudioEncoder` | public struct | `sources/gemma-audio-evaluation/gemma-audio-encoder.swift`. |
| `muesli_localvqe_create` | C function | `sources/local-vqe-bridge/LocalVQEBridge.c`. |

---

## 7. VALIDATION

```bash
bash scripts/fork.sh build
```

Run it from the root of the repository that holds the app folder. Its last output line starts with `ok`.

This file states no test command. Section 3 of the [fork README](../../fork/README.md) holds the test gate command.

---

## 8. RELATED

- [App root README](../../README.md)
- [Architecture document](../../ARCHITECTURE.md)
- [fork README](../../fork/README.md)
- [MuesliCore sources](sources/muesli-core/README.md)
- [MuesliNativeApp sources](sources/muesli-native-app/README.md)
- [MuesliNativeAppShell sources](sources/muesli-native-app-shell/README.md)
- [MuesliCLI sources](sources/muesli-cli/README.md)
- [Gemma audio evaluation](sources/gemma-audio-evaluation/README.md)
- [MuesliLLM](sources/muesli-llm/README.md)
- [MuesliTests](tests/muesli-tests/README.md)
