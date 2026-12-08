---
title: "Chunk cut waits for the speech end"
description: "When a meeting audio chunk reaches its maximum length during speech, the cut waits for the end of speech before it rotates."
trigger_phrases:
  - "chunk cut waits for the speech end"
  - "forced chunk rotation"
  - "maximum chunk duration"
  - "streaming vad chunk boundary"
version: 1.0.0.0
---

# Chunk cut waits for the speech end

## 1. OVERVIEW

When a meeting audio chunk reaches its maximum length during speech, the cut waits for the end of speech before it rotates.

In this fork, a forced audio chunk cut that falls during speech waits for the end of speech, for at most `hardLimitExtension` more, and then cuts anyway. A user does not operate it. It decides where a long meeting chunk ends, so a new live transcript segment starts after the speech ends, unless the speech runs past that extra time.

---

## 2. HOW IT WORKS

`configureRealtimeAudioCallbacks` creates one `StreamingVadController` for the microphone stream and one for the system stream. Every audio block goes to `processAudio`, and the controller drains its queue one chunk at a time so a single chunk is in flight against the mutable stream state. A speech end from the VAD calls `onChunkBoundary`, and `rotateChunkOnQueue` closes the microphone chunk and sends it to transcription.

`start` schedules `maxDurationTimer` with `maxChunkDuration`. On each fire, `handleMaxDurationTimer` compares the elapsed time with `minChunkDuration`. When no speech is active it rotates at once. During speech it sets `rotationPending` and moves the timer forward by `hardLimitExtension`, and it writes `[vad] max chunk duration reached during speech, waiting for speech end` to stderr. When speech never ends, that later fire performs the rotation and writes `[vad] max chunk duration reached, forcing rotation`.

A speech end while `rotationPending` is set rotates the chunk and clears the flag, so the pending cut is spent on the sentence it was waiting for. The convenience initializer for a meeting sets the minimum and the maximum chunk duration, and the hard limit extension keeps its default value.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/streaming-vad-controller.swift` | Shared | line 16: StreamingVadController holds the speech state and defers the forced cut until speech ends |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Handler | line 1178: rotateChunkOnQueue closes the microphone chunk when the controller reports a boundary |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/streaming-vad-controller-tests.swift` | Automated test | Names `StreamingVadController` and checks that a forced cut during speech waits, that the hard limit still cuts and that silence cuts at once |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/forced-chunk-rotation.md`
- Origin: fork-changed (defer-forced-chunk-rotation-to-speech-end)

Related references:
- [live-transcript.md](live-transcript.md) - Live transcript
- [meeting-microphone.md](meeting-microphone.md) - Meeting microphone capture
