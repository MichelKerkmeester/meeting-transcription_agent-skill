---
title: "Core Audio tap capture"
description: "The Core Audio tap backend records the system audio mix from a private aggregate device during a meeting."
trigger_phrases:
  - "core audio tap capture"
  - "core audio tap"
  - "process tap"
  - "system audio recording permission"
version: 1.0.0.0
---

# Core Audio tap capture

## 1. OVERVIEW

The Core Audio tap backend records the system audio mix from a private aggregate device during a meeting.

`MeetingSession` creates this backend when `useCoreAudioTap` is true, which is the default.

---

## 2. HOW IT WORKS

### Capture

`CoreAudioSystemRecorder` creates a global stereo process tap through `start` that excludes muesli's own process. The tap feeds a private aggregate device named "Muesli System Audio". The device uses the UID `com.muesli.system-audio-tap`. A second attempt uses `com.muesli.system-audio-tap-fallback` when the first UID is taken.

`makeAggregateDeviceDescription` sets `kAudioAggregateDeviceTapAutoStartKey` to false, so the recorder starts the device with `AudioDeviceStart` even while the mix is silent. Buffers are mixed to mono. When the tap rate differs from `targetSampleRate` of 16 kHz, `AVAudioConverter` resamples them. Converted samples go to a temporary WAV and to `onPCMSamples`.

### Permissions

`checkSystemAudioPermission` tests access by creating and destroying a tap. `requestSystemAudioAccess` starts a short tap recording and polls that check every 300 milliseconds for up to 12 seconds. The General settings pane shows a "System Audio" permission row while `useCoreAudioTap` is on.

### Recovery

A default output change does not rebuild the tap. `restartTapForDefaultOutputDeviceChange` records the transition and calls `onRouteChange`. A failed rebuild retries after 2 seconds and then 5 seconds under `RebuildRetryPolicy`. When the budget runs out, `captureIsDead` becomes true and `onCaptureFailure` reports the error.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/core-audio-system-recorder.swift` | Shared | line 87: CoreAudioSystemRecorder creates the tap and the aggregate device |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Shared | Creates this backend when `useCoreAudioTap` is true |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "System Audio" permission row and requests access |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/core-audio-system-recorder-tests.swift` | Automated test | Checks the tap description, the aggregate description and the rebuild retry policy |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/core-audio-tap.md`
- Origin: upstream

Related references:
- [system-audio-capture.md](system-audio-capture.md) - Records system audio with ScreenCaptureKit
- [echo-cancellation.md](echo-cancellation.md) - Removes speaker playback from the microphone input
