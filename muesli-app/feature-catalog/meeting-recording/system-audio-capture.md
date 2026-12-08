---
title: "System audio capture"
description: "muesli captures the audio that other apps play and adds it to the meeting as the system audio track."
trigger_phrases:
  - "system audio capture"
  - "system audio recorder"
  - "record other participants"
  - "screen audio capture"
version: 1.0.0.0
---

# System audio capture

## 1. OVERVIEW

muesli captures the audio that other apps play and adds it to the meeting as the system audio track.

`MeetingSession` creates this backend when `useCoreAudioTap` is false. With the default configuration the Core Audio tap backend records system audio instead.

---

## 2. HOW IT WORKS

`SystemAudioRecorder` opens a temporary WAV file in the `muesli-system-audio` directory through `start` and starts an `SCStream` on the first display. The recorder registers an audio output only. `capturesAudio` is true, `minimumFrameInterval` is one frame per second and the configuration sets `width` and `height` to 2.

`sampleRate` sets the stream to 16 kHz and `channels` sets mono output. `excludesCurrentProcessAudio` keeps muesli's own playback out of the capture. Each buffer is converted to Int16 and mixed to mono. An integer buffer that is not 16 bit interleaved PCM at the stream rate is counted as unsupported and dropped. The samples are written to the WAV and passed to `onPCMSamples`.

`start` allows 5 seconds for the stream to begin. It fails after that deadline and removes the partial file. `pause` and `resume` gate the callback without stopping the stream. `stop` stops the capture and writes the final WAV header. It returns the file URL.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/system-audio-recorder.swift` | Shared | line 10: SystemAudioRecorder runs the ScreenCaptureKit audio stream |
| `native/muesli-native/sources/muesli-native-app/core-audio-system-recorder.swift` | Shared | line 14: SystemAudioCapturing declares the contract both system audio backends implement |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Shared | Creates this backend when `useCoreAudioTap` is false |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/core-audio-system-recorder-tests.swift` | Automated test | Checks that `SystemAudioRecorder` reports no capture failure recovery |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/system-audio-capture.md`
- Origin: upstream

Related references:
- [core-audio-tap.md](core-audio-tap.md) - Records system audio with a Core Audio process tap
- [start-stop-meeting.md](start-stop-meeting.md) - Starts and stops the meeting capture
