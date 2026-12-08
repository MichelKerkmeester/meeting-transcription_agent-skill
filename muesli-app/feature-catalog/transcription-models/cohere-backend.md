---
title: "Cohere Transcribe backend"
description: "The Cohere Transcribe backend transcribes dictation with a selected language and returns the text when processing finishes."
trigger_phrases:
  - "cohere transcribe backend"
  - "cohere transcribe"
  - "cohere language"
  - "cohere model"
version: 1.0.0.0
---

# Cohere Transcribe backend

## 1. OVERVIEW

The Cohere Transcribe backend transcribes dictation with a selected language and returns the text when processing finishes.

Users meet it as the "Cohere Transcribe" card on the "Models" screen, which carries a "Language" menu.

---

## 2. HOW IT WORKS

The "Cohere Transcribe" card on the "Models" screen carries a "Language" menu. Settings shows "Cohere language" when Cohere is the dictation model. `selectCohereLanguage` saves the choice and `CohereTranscribeLanguage` turns it into the prompt token ids for the decoder.

`CohereTranscribeTranscriber` resolves the model folder, loads the encoder plus the prefill and decode decoders and starts a background warmup. A dictation is resampled, split into chunks with overlap and converted to mel spectrograms. The models generate token ids and `CohereTranscribeUtils` merges the chunk texts and removes special tokens and repeated tails.

The "Watch text appear during hands-free mode" control does not appear when Cohere is the dictation model, so the text arrives after the recording is processed. During dictation, a voice activity check skips Cohere for silent audio when voice activity detection is available.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/cohere-transcribe-backend.swift` | Shared | line 1195: CohereTranscribeTranscriber downloads or resolves the model, transcribes files and runs the background warmup |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | Routes dictation to Cohere and skips silent audio before inference |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Draws the "Cohere Transcribe" card with its "Language" menu |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Cohere language" row |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the `cohere_language` setting |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `selectCohereLanguage` saves the language code |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Defines `BackendOption.cohereTranscribe` and `resolvedCohereLanguage` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/transcription-runtime-tests.swift` | Automated test | Checks `CohereTranscribeLanguage` prompt ids and `CohereTranscribeUtils` merge and cleanup rules |
| `native/muesli-native/tests/muesli-tests/muesli-cleanup-v2-tests.swift` | Automated test | Checks the `CohereTranscribeModelStore` cache folder and the `CohereTranscribeTranscriber` load path |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/cohere-backend.md`
- Origin: upstream

Related references:
- [models-page.md](models-page.md) - Describes the model cards and activation controls
- [whisper-language.md](whisper-language.md) - Covers another per-model language choice
