---
title: "OpenRouter dictation backend"
description: "The OpenRouter dictation backend sends the finished recording to OpenRouter and uses the returned text as the dictation result."
trigger_phrases:
  - "openrouter dictation backend"
  - "openrouter dictation model"
  - "openrouter transcription"
  - "custom model id openrouter"
version: 1.0.0.0
---

# OpenRouter dictation backend

## 1. OVERVIEW

The OpenRouter dictation backend sends the finished recording to OpenRouter and uses the returned text as the dictation result.

The user picks "OpenRouter" in the "Provider" row of the "Speech Recognition" section in Settings, then connects an account and chooses a model.

---

## 2. HOW IT WORKS

`DictationProvider` offers the choice labeled "OpenRouter". `makeSelectedHostedDictationSession` builds an `OpenRouterHostedDictationSession`, which reports the backend as `openrouter-stt`. The hosted session takes no live audio. When dictation stops, `OpenRouterTranscriptionClient` posts the WAV file to its `endpoint` as `input_audio` with the model id, using `requestTimeout` for the request timeout.

The "Model" row lists the models from the OpenRouter catalog. `OpenRouterModelCatalogClient` asks for the `transcription` scope, and `transcriptionPresets` keeps the models that produce transcription, sorted by name. A "Retry" button reloads the catalog after a failed load. The "Custom model ID" row accepts any model id in the placeholder form "provider/model", and `selectOpenRouterDictationModel` saves the trimmed value.

A response must carry text, and an empty transcript raises `emptyTranscript` on `OpenRouterTranscriptionError` instead of counting as success. Server messages are collapsed to one line and cut to 240 characters before display. Without a key the app blocks dictation with "OpenRouter is not connected. Connect it in Settings → Dictation." Without a model it asks for one with "Choose an OpenRouter transcription model in Settings → Dictation." A failed request can fall back to the local model through `shouldFallback` on `HostedDictationFallbackPolicy`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/open-router-transcription-client.swift` | Shared | line 47: OpenRouterTranscriptionClient builds the request, decodes the text and maps errors |
| `native/muesli-native/sources/muesli-native-app/hosted-dictation-session.swift` | Shared | line 45: OpenRouterHostedDictationSession transcribes the finished WAV and reports `openrouter-stt` |
| `native/muesli-native/sources/muesli-native-app/dictation-provider.swift` | Shared | line 10: DictationProvider declares the provider choice labeled "OpenRouter" |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 1420: transcriptionPresets keeps the catalog models that produce transcription |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 3858: selectOpenRouterDictationModel saves the trimmed model id |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1075: openRouterDictationSettingsRows lays out the "Account", "Model" and "Custom model ID" rows |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/open-router-transcription-client-tests.swift` | Automated test | Covers the request shape, the required credential and model, the decoded text and the fallback policy |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/openrouter-dictation-backend.md`
- Origin: upstream

Related references:
- [openai-dictation-backend.md](openai-dictation-backend.md) - The other hosted dictation provider
- [models-page.md](models-page.md) - Lists the local models used as the fallback
