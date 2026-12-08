---
title: "Whisper speech backend"
description: "The Whisper backend loads a WhisperKit Core ML model and returns text with optional segment and word timings for dictation, live captions and meetings."
trigger_phrases:
  - "whisper speech backend"
  - "whisper model size"
  - "download whisper"
  - "whisper variant"
version: 1.0.0.0
---

# Whisper speech backend

## 1. OVERVIEW

The Whisper backend loads a WhisperKit Core ML model and returns text with optional segment and word timings for dictation, live captions and meetings.

A person picks a size in the "Whisper" card of the "Models" screen. The multilingual variants also offer a language, and the English-only variants keep English decoding.

---

## 2. HOW IT WORKS

The `loadModel` method on `WhisperKitTranscriber` loads one model per transcriber and returns at once when that same model is already loaded. `makeWhisperKit` asks `ManagedASRModelDownloader.loadValidated` for the files, then builds a `WhisperKitConfig` whose audio encoder and text decoder run on the Neural Engine. The transcriber holds a decode permit across model selection and inference, so only one decode runs at a time.

`makeDecodeOptions` reads `WhisperKitLanguage.preferenceForLoadedModel`. A multilingual model with `.auto` turns on detection, a pinned value becomes the decode language, and an English-only model keeps default English decoding. `supportsWhisperLanguageSelection` on `BackendOption` hides the language menu on those English-only variants.

`transcribe` returns the joined text with optional segment and word timings. In this fork it first adds the meeting vocabulary as `promptTokens`. `transcribePreview` passes `allowDownload: false` and sets `temperatureFallbackCount` to zero, so a live window hands back its hypothesis and waits for more audio. `isModelDownloaded` and `deleteModel` go through `ManagedASRModelPlans.whisperKit`, so the installed check, the download and the delete share one directory rule. In the "Models" screen the "Whisper" card has a "Variant" menu and a "Language" menu.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/whisper-cpp-backend.swift` | Shared | line 9: WhisperKitTranscriber loads a WhisperKit model, builds the decode options and decodes audio |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | WhisperKitLanguage and BackendOption declare the language choices, the Whisper variants and the language menu rule |
| `native/muesli-native/sources/muesli-core/managed-asr-model-downloads.swift` | Shared | ManagedASRModelPlans.whisperKit resolves the install directory, the download and the delete path |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | The "Whisper" card shows the "Variant" and "Language" menus and the download controls |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/backend-tests.swift` | Automated test | Suite "WhisperKitTranscriber" checks that every Whisper option uses the whisper backend and a WhisperKit variant name |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the decode options that WhisperKitTranscriber.makeDecodeOptions builds for multilingual models |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/whisper-backend.md`
- Origin: fork-changed (meeting-custom-words)

Related references:
- [models-page.md](models-page.md) - The screen that offers the "Whisper" card
- [whisper-language.md](whisper-language.md) - The language choice this backend applies
