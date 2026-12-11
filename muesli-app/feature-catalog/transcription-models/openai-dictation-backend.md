---
title: "OpenAI dictation backend"
description: "The OpenAI dictation backend streams microphone audio to OpenAI over a WebSocket and uses the returned transcript as the dictation result."
trigger_phrases:
  - "openai dictation backend"
  - "openai dictation model"
  - "openai api key dictation"
  - "gpt-live-transcribe"
  - "gpt-transcribe"
version: 1.0.0.0
---

# OpenAI dictation backend

## 1. OVERVIEW

The OpenAI dictation backend streams microphone audio to OpenAI over a WebSocket and uses the returned transcript as the dictation result.

The user picks "OpenAI" in the "Provider" row of the "Speech Recognition" section in Settings, then adds a key.

---

## 2. HOW IT WORKS

`DictationProvider` offers the choice labeled "OpenAI". With that provider selected, the "API Key" row stores the key in `openAIAPIKey`. `resolvedOpenAIAPIKey` falls back to the `OPENAI_API_KEY` environment variable when the field is empty.

`makeSelectedHostedDictationSession` builds an `OpenAIHostedDictationSession` for the dictation run. The recorder buffers are forwarded while the user speaks. `OpenAIRealtimeTranscriptionSession` opens the `endpoint` of `OpenAIRealtimeProtocol` and sends the chosen model in the `session.update` message. `OpenAIRealtimePCMEncoder` turns the 16 kHz samples into 24 kHz PCM16 audio. When dictation stops, `finish` sends `input_audio_buffer.commit` and waits for the final transcript with the default 30 second timeout.

The "Model" row appears once a key is set and offers the presets from `modelPresets` on `OpenAITranscriptionClient`, with `defaultModel` used when the value is empty. The "Connection" row has a "Test connection" button that opens a session through `testConnection` and closes it again. A missing key blocks the start of dictation with the message "OpenAI API key not configured. Add one in Settings → Dictation." When the hosted call fails, `shouldFallback` on `HostedDictationFallbackPolicy` allows the recorded WAV to be transcribed by the local fallback model. A successful hosted transcript skips transcript cleanup.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/openai-transcription-client.swift` | Shared | line 376: OpenAITranscriptionClient holds the model presets, the default model and the connection test |
| `native/muesli-native/sources/muesli-native-app/hosted-dictation-session.swift` | Shared | line 20: OpenAIHostedDictationSession forwards live audio and reports the backend as `openai-realtime` |
| `native/muesli-native/sources/muesli-native-app/dictation-provider.swift` | Shared | line 10: DictationProvider declares the provider choice labeled "OpenAI" |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 13821: makeSelectedHostedDictationSession builds the OpenAI session for a dictation run |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1041: openAIDictationSettingsRows lays out the "API Key", "Model" and "Connection" rows |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks model normalization, the realtime session payload and the PCM encoder output |

---

## 4. SOURCE METADATA

- Group: Transcription models
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcription-models/openai-dictation-backend.md`
- Origin: upstream

Related references:
- [openrouter-dictation-backend.md](openrouter-dictation-backend.md) - The other hosted dictation provider
- [models-page.md](models-page.md) - Lists the local models used as the fallback
