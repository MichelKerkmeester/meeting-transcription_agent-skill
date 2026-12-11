---
title: "Granite Speech backend"
description: "The Granite Speech backend loads IBM's Granite Speech 4.1 model through MLX and transcribes audio on the GPU."
trigger_phrases:
  - "granite speech backend"
  - "granite speech 4.1"
  - "mlx speech model"
  - "download granite speech"
version: 1.0.0.0
---

# Granite Speech backend

## 1. OVERVIEW

The Granite Speech backend loads IBM's Granite Speech 4.1 model through MLX and transcribes audio on the GPU.

A person finds the "Granite Speech 4.1" card in the "Experimental" section of the "Models" screen. That section opens from its heading.

---

## 2. HOW IT WORKS

`MLXSpeechTranscriber.loadModels` returns at once when the same model is already loaded. Otherwise it asks `ManagedASRModelDownloader.loadValidated` for the `ManagedASRModelPlans.graniteSpeech41` plan and materializes the files with `GraniteSpeechModel.fromModelDirectory`. A warm model stays in one actor, and a load for the other MLX model replaces it.

The model downloads about 4.6 GB into `~/.cache/muesli/models/mlx-speech/granite-speech-4.1-2b`. `MLXSpeechModel.isDownloaded` checks that plan, and `deleteModelFiles` removes the folder. The card shows the "~4.6 GB" size label and offers "Download".

Granite is strongest on English, with French, German, Spanish, Portuguese and Japanese, so the card lists no language menu. `granite.generate(audio:punctuate:)` asks for punctuation, and the measured English sample still came back in lower case without it.

MLX aborts the process without its shader library, so `MLXShaderLibrary.prepare` runs before MLX loads and throws `MLXSpeechError.shaderLibraryMissing` when none is found. `locate` reads `MUESLI_MLX_METALLIB`, then the app bundle, then `mlx.metallib` in `~/.cache/muesli/models/mlx-speech/` through `userShaderLibraryURL`, and `prepare` sets `GPU.metallib` once. This fork's build ships no library because the Metal Toolchain is not installed, so both MLX models refuse until a library is provided, either by a rebuild with the toolchain or by an `mlx.metallib` that `locate` finds.

`MLXSpeechTranscriber.transcribe` loads the model when it is not the loaded one, resamples the file to 16 kHz through `loadAudioArray` and calls `granite.generate(audio:punctuate:)`. `transcribeWithMLXSpeech` sends the model with a nil language, so Granite ignores a language choice. The transcriber returns the text alone, and `transcribeWithMLXSpeech` wraps it in one segment, which the recording replay times by its window.

`BackendOption.graniteSpeech41` declares the "Granite Speech 4.1" card and lists it in `experimental`. `supportsMeetingTranscription` accepts the `mlx-speech` backend, so a re-transcription and the Final transcript menu accept the model. `NativeFileTranscriptionModel.graniteSpeech41` names the stable `granite-speech-4.1` value of `muesli-cli transcribe`, and `TranscribeModel.graniteSpeech41` parses it.

Measured on this Mac with the Homebrew MLX shader library: Granite transcribed an English sample word for word, in lower case without punctuation, and a French sample.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/mlx-speech-backend.swift` | Shared | line 11: MLXSpeechModel names Granite Speech 4.1 and Voxtral Mini and maps each to its plan |
| `native/muesli-native/sources/muesli-native-app/mlx-speech-backend.swift` | Shared | line 52: MLXShaderLibrary finds the Metal shader library or refuses before MLX loads |
| `native/muesli-native/sources/muesli-native-app/mlx-speech-backend.swift` | Shared | line 131: MLXSpeechTranscriber holds one MLX model and transcribes audio on the GPU |
| `native/muesli-native/sources/muesli-core/managed-asr-model-downloads.swift` | Shared | line 350: graniteSpeech41 downloads the pinned Granite Speech files into the MLX speech folder |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 241: BackendOption.graniteSpeech41 declares the "Granite Speech 4.1" card in the experimental section |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 388: supportsMeetingTranscription accepts the `mlx-speech` backend |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | line 2236: transcribeWithMLXSpeech sends the model and a nil language to MLXSpeechTranscriber |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | line 2318: deleteModelFiles removes the Granite Speech 4.1 cache folder |
| `native/muesli-native/sources/muesli-native-app/native-file-transcriber.swift` | Shared | line 20: graniteSpeech41 maps `granite-speech-4.1` to the MLX speech backend |
| `native/muesli-native/sources/muesli-cli/transcribe-command.swift` | Handler | line 30: graniteSpeech41 accepts `--model granite-speech-4.1` |
| `native/muesli-native/Package.swift` | Shared | line 29: mlx pins the mlx-audio-swift package at 0.1.7, the last release that accepts mlx-swift 0.32.3 |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/mlx-speech-backend-tests.swift` | Automated test | Checks the pinned repositories and cache folders, the environment override, the candidate order, the missing library refusal and the model metadata |
| `native/muesli-native/tests/muesli-tests/mlx-speech-wiring-tests.swift` | Automated test | Checks that both cards join the catalog, support meeting transcription and map the native file models |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks that every backend is known and that the MLX models support meeting transcription |
| `native/muesli-native/tests/muesli-tests/muesli-cli-tests.swift` | Automated test | Checks the `--model` values of `muesli-cli transcribe` and the native file models on macOS 14 |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/granite-speech-backend.md`
- Origin: fork-added (mlx-speech-models)

Related references:
- [models-page.md](models-page.md) - The screen that offers the "Granite Speech 4.1" card
- [model-downloads.md](model-downloads.md) - Transfers the model files this backend loads
- [../command-line/transcribe.md](../command-line/transcribe.md) - Transcribes an audio file with `--model granite-speech-4.1`
