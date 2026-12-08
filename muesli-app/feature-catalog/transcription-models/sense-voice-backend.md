---
title: "SenseVoice backend"
description: "The SenseVoice backend transcribes audio locally with the SenseVoice Small model."
trigger_phrases:
  - "sensevoice backend"
  - "sensevoice small"
  - "sensevoice model"
  - "local transcription model"
version: 1.0.0.0
---

# SenseVoice backend

## 1. OVERVIEW

The SenseVoice backend transcribes audio locally with the SenseVoice Small model.

Users meet it as the "SenseVoice Small" card in the "Experimental" section of the "Models" screen.

---

## 2. HOW IT WORKS

The "SenseVoice Small" card sits in the "Experimental" section of the "Models" screen. "Download" fetches the FluidAudio model files and "Set Active" makes it the dictation model. Deleting the model removes the cached files.

`SenseVoiceTranscriber` loads the model through `ManagedASRModelPlans.senseVoice()` at int8 precision, creates a `SenseVoiceManager` and warms it up with silent audio. `SenseVoiceTranscriber` passes a dictation to `SenseVoiceManager` and returns the text with a processing time. The backend has no language menu and no timestamped segments.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/sense-voice-backend.swift` | Shared | line 9: SenseVoiceTranscriber downloads or loads the model, warms it up and transcribes files |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | Routes dictation to SenseVoice and returns plain text |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Draws the "SenseVoice Small" card in the "Experimental" section |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Defines `BackendOption.senseVoiceSmall` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/backend-tests.swift` | Automated test | Checks `SenseVoiceTranscriber` cache paths, download label and experimental catalog placement |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/sense-voice-backend.md`
- Origin: upstream

Related references:
- [models-page.md](models-page.md) - Describes the model cards and activation controls
- [model-downloads.md](model-downloads.md) - Covers model file downloads and deletion
