---
title: "Nemotron streaming backend"
description: "The Nemotron streaming backend turns speech into live text while dictation or a meeting is running."
trigger_phrases:
  - "nemotron streaming backend"
  - "nemotron 3.5"
  - "nemotron 3.5 multilingual"
  - "nemotron language"
  - "live transcript model"
version: 1.0.0.0
---

# Nemotron streaming backend

## 1. OVERVIEW

The Nemotron streaming backend turns speech into live text while dictation or a meeting is running.

Users meet it as the "Nemotron 3.5 Multilingual" card on the "Models" screen and as the "Nemotron language" setting.

---

## 2. HOW IT WORKS

The "Nemotron 3.5 Multilingual" card appears under "Live Meetings" on the "Models" screen. "Set Active" makes it the live caption backend and turns on live streaming partials. This backend supplies both the live text and the saved transcript. When the installed revision differs from the repository revision, the card shows "A newer model build is available." with an "Update" button.

`Nemotron35StreamingTranscriber` loads the preprocessor, encoder, decoder and joint Core ML models. It keeps a stream state and decodes one `chunkSamples` chunk at a time. The meeting engine buffers captured audio, appends each decoded chunk to the running text and sends the full text to the caption handler. The full-file path walks the same chunks and returns the joined text.

The "Language" menu on the card and the "Nemotron language" setting map a choice to a `promptId`. `auto` selects the auto-detect id. When Nemotron is the dictation model, a hands-free session starts a streaming dictation session, and in paste mode words appear in the active app while the user speaks, unless an app formatting rule buffers the session. A held key records first and transcribes on release. A language change calls `setNemotron35PromptId` before the next session starts.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/nemotron35-streaming-backend.swift` | Shared | line 19: Nemotron35StreamingTranscriber loads the Core ML bundle, decodes streaming chunks and transcribes full files |
| `native/muesli-native/sources/muesli-core/nemotron35-model-store.swift` | Shared | Stores the model files and records the installed revision |
| `native/muesli-native/sources/muesli-native-app/meeting-streaming-partial-session.swift` | Shared | Feeds meeting audio to the Nemotron transcriber and publishes the running text |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Draws the "Nemotron 3.5 Multilingual" card with the "Language" menu and the update control |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Nemotron language" control for the live transcript |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the `nemotron_language` setting |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | Holds the selected prompt id and routes full-file dictation to the transcriber |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Saves the language choice and starts the streaming dictation session |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Defines `BackendOption.nemotron35Multilingual`, `Nemotron35Language` and `MeetingLiveCaptionBackend` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/nemotron-streaming-tests.swift` | Automated test | Covers `Nemotron35StreamingTranscriber` stream state, chunk decoding and file ownership |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/nemotron-backend.md`
- Origin: upstream

Related references:
- [models-page.md](models-page.md) - Describes the model cards and activation controls
- [apple-speech-backend.md](apple-speech-backend.md) - Covers the other live caption backend that also writes the saved transcript
