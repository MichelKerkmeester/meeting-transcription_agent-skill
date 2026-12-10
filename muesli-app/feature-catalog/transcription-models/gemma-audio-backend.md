---
title: "Gemma audio backend"
description: "The Gemma audio backend transcribes a dictation recording on this Mac with the native MLX engine for the selected Gemma 4 model."
trigger_phrases:
  - "gemma audio backend"
  - "gemma 4 dictation model"
  - "gemma 4 e2b"
  - "gemma 4 e4b"
  - "local gemma transcription"
version: 1.0.0.0
---

# Gemma audio backend

## 1. OVERVIEW

The Gemma audio backend transcribes a dictation recording on this Mac with the native MLX engine for the selected Gemma 4 model.

The user meets the model cards on the "Models" screen and picks one in the "Dictation model" row in Settings.

---

## 2. HOW IT WORKS

`gemma4E2BLiteRT` and `gemma4E4BLiteRT` define the dictation options for the Gemma 4 models. A recording goes to a shared `GemmaNativeAudioTranscriber` engine for the selected model when `GemmaNativeAudioPolicy` enables it, and to `Gemma4LiteRTTranscriber` otherwise. That actor loads the model files before the first decode.

The `transcribe` function reads the recording as a mono WAV. The check at the top of the function requires a 16 kHz sample rate and at most 480000 samples, and throws `GemmaAudioError.invalid` with the message "Native Gemma expects 16 kHz mono audio up to 30 seconds". `isDigitalSilence` short-circuits the decode: when the absolute value of every sample is at or below 0.0000001, the function returns an empty result with `skippedSilence` set. Otherwise the Silero detector runs, and the same empty result comes back when no window scores above 0.5 probability. Generated text is rejected when the decode did not complete or contains a control token, a prompt leak or an assistant reply, and the user sees "Gemma could not produce a complete transcription. Please try again."

The "Models" screen lists the model cards in the "Experimental" group. Settings shows the selected model in the "Dictation model" row. When Gemma 4 is also the cleanup backend, that row adds the note "Gemma 4 dictation is unavailable while Gemma 4 is the cleanup backend." The engine is declared for macOS 15 and later.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/gemma-native-audio-transcriber.swift` | Shared | line 56: GemmaNativeAudioTranscriber holds the engine per model, the silence checks and the output check |
| `native/muesli-native/sources/muesli-native-app/gemma4-litert-backend.swift` | Shared | line 53: Gemma4LiteRTModel declares the model cases with the labels "Gemma 4 E2B" and "Gemma 4 E4B" |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 181: gemma4E2BLiteRT describes the dictation option the models list and the dictation menu show |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Lists the Gemma 4 cards in the "Experimental" group of the "Models" screen |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 966: dictationModelSettingsSection shows the "Dictation model" row and its note |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/gemma-native-audio-tests.swift` | Automated test | Builds `GemmaNativeAudioTranscriber` engines and checks quiet speech, rejected output and the shared engine lifecycle |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/gemma-audio-backend.md`
- Origin: upstream

Related references:
- [models-page.md](models-page.md) - Lists every model and starts its download
- [qwen3-backend.md](qwen3-backend.md) - Another local model in the same Experimental group
