---
title: "Live streaming dictation"
description: "With a local streaming model the transcript appears at the cursor while the user speaks, chunk by chunk."
trigger_phrases:
  - "live streaming dictation"
  - "streaming dictation"
  - "nemotron 3.5 multilingual"
  - "live text at the cursor"
version: 1.0.0.0
---

# Live streaming dictation

## 1. OVERVIEW

With a local streaming model the transcript appears at the cursor while the user speaks, chunk by chunk.

The user selects the "Nemotron 3.5 Multilingual" model and starts a hands-free dictation session.

---

## 2. HOW IT WORKS

With the local provider and the "Nemotron 3.5 Multilingual" model, a hands-free dictation session uses `StreamingDictationController`. `start` begins microphone capture at once and creates the recognizer state in the background, so early audio stays queued. The captured samples are sliced into chunks of `chunkSamples` samples, and `drainQueue` transcribes one chunk at a time. `onPartialText` receives the full transcript so far.

The controller types only the new part of each update. `receiveNemotronStreamingPartial` compares the new full text with `previousStreamText`. In paste mode, unless a formatting rule for the target app buffers the session, it sends the delta to `typeText` in `PasteController`, so the text appears at the cursor without touching the clipboard.

`stop` closes capture, drains the queued audio, waits up to `stopStreamStateTimeout` for the recognizer state and returns the final transcript. `cancel` stops the recorder and resets the session without a final transcript. `currentPower` reports the microphone level that the recording indicator uses. There is no separate switch for dictation streaming. The selected local model decides the path.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/streaming-dictation-controller.swift` | Handler | line 28: StreamingDictationController records audio, transcribes chunks and reports the accumulated transcript |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 14134: receiveNemotronStreamingPartial types the new delta and startNemotronStreamingAsync builds the controller |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Lists nemotron35Multilingual as the streaming backend with the label "Nemotron 3.5 Multilingual" |
| `native/muesli-native/sources/muesli-native-app/dictation-provider.swift` | Shared | Restricts the streaming path to the local provider |
| `native/muesli-native/sources/muesli-native-app/paste-controller.swift` | Shared | typeText posts the text as keyboard events |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/nemotron-streaming-tests.swift` | Automated test | Covers the streaming controller start, stop, drain and failure paths |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/streaming-dictation.md`
- Origin: upstream

Related references:
- [buffered-live-preview.md](buffered-live-preview.md) - Show committed text while speaking
- [dictation-paste.md](dictation-paste.md) - Place the finished transcript in the target app
