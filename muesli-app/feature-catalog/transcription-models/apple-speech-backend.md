---
title: "Apple Speech backend"
description: "The Apple Speech backend transcribes audio with the system speech analyzer and the language assets that the operating system manages."
trigger_phrases:
  - "apple speech backend"
  - "apple speech"
  - "apple speech language"
  - "system speech analyzer"
version: 1.0.0.0
---

# Apple Speech backend

## 1. OVERVIEW

The Apple Speech backend transcribes audio with the system speech analyzer and the language assets that the operating system manages.

Users meet it as the "Apple Speech" card on the "Models" screen. When it supplies the final transcript, Settings shows "Set in Models → Apple Speech".

---

## 2. HOW IT WORKS

The "Apple Speech" card appears on the "Models" screen only when the system speech analyzer is available. The operating system manages the model, so the card shows "Available" and has no Delete button. "Set Active" makes it the dictation model. The same card under "Live Meetings" can make it the live caption model.

The card's "Language" menu lists a system language entry and the locales that the speech analyzer reports. `AppleSpeechAnalyzerTranscriber` resolves the requested locale in `prepare`, reserves it with `AssetInventory`, installs missing assets and verifies the analyzer. When `ManagedASRModelDownloader.localOnly` is set, `prepare` only resolves the locale and fails unless its assets are installed. `prepareAndRetain` keeps a lease for each active use and `releaseUse` ends it. Settings shows "Set in Models → Apple Speech" when Apple Speech supplies the final transcript.

`AppleSpeechAnalyzerTranscriber` uses `transcribe` to run `SpeechAnalyzer` over the file with a `SpeechTranscriber`. `AppleSpeechTranscriptAccumulator` keeps final results and replaces provisional text that overlaps them. The result carries the joined text and the final segments. An empty result raises `AppleSpeechAnalyzerError.emptyTranscript`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/apple-speech-analyzer-backend.swift` | Shared | line 279: AppleSpeechAnalyzerTranscriber prepares locales, runs the system analyzer and accumulates results |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Draws the "Apple Speech" card and its "Language" menu |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows "Set in Models → Apple Speech" for the final transcript language |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Defines `BackendOption.appleSpeechAnalyzer` and `MeetingLiveCaptionBackend` |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `selectAppleSpeechLanguage` saves the chosen locale identifier |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the `apple_speech_language` setting |
| `native/muesli-native/sources/muesli-native-app/meeting-streaming-partial-session.swift` | Shared | Builds the Apple Speech meeting engines with retained locale leases |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Shared | Prepares and transcribes with Apple Speech and manages use leases |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/apple-speech-analyzer-backend-tests.swift` | Automated test | Checks `AppleSpeechTranscriptAccumulator` result handling, `AppleSpeechLanguageOption` locale rules and `AppleSpeechInitialReservationPolicy` |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/apple-speech-backend.md`
- Origin: upstream

Related references:
- [models-page.md](models-page.md) - Describes the model cards and activation controls
- [nemotron-backend.md](nemotron-backend.md) - Covers the other live caption backend that also writes the saved transcript
