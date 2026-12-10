---
title: "Meeting microphone capture"
description: "muesli records the meeting microphone on its own capture graph and follows the input route while the meeting runs."
trigger_phrases:
  - "meeting microphone capture"
  - "meeting microphone"
  - "record the microphone in a meeting"
  - "automatic microphone"
version: 1.0.0.0
---

# Meeting microphone capture

## 1. OVERVIEW

muesli records the meeting microphone on its own capture graph and follows the input route while the meeting runs.

The "Microphone" row in the Meetings settings pane chooses the input. "Automatic" follows the system default input.

---

## 2. HOW IT WORKS

The controller installs a `RouteAwareMeetingMicRecorder` for the meeting and assigns the input route before capture starts. During the recording the recorder keeps a capture graph for that input and forwards blocks of `MicrophoneCaptureAudio` through `onRawPCMSamples`.

With "Automatic" the recorder follows the system default input through `StreamingMicRecorder`. A chosen device uses `AudioQueueInputRecorder` and falls back to `StreamingMicRecorder` through `FallbackStreamingDictationRecorder`. A change to the row applies to the running meeting and to later meetings.

When the system default input moves during a live recording, the recorder prepares a replacement graph and promotes it after the new graph starts and produces audio. A replacement that produces no audio within the `handoffTimeout` of 5 seconds fails with "The selected microphone did not produce audio." and the current route keeps recording.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-mic-recording.swift` | Shared | line 49: MeetingMicRecording declares the recorder contract the session uses |
| `native/muesli-native/sources/muesli-native-app/meeting-mic-recording.swift` | Shared | line 208: RouteAwareMeetingMicRecorder builds the graph for the chosen input and swaps it on route changes |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 8886: installMeetingCapture creates the recorder and assigns the meeting input route |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Microphone" row in the Meetings settings pane with its "Automatic" choice |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/route-aware-meeting-mic-recorder-tests.swift` | Automated test | Exercises route handoffs and promotion on `RouteAwareMeetingMicRecorder` |
| `native/muesli-native/tests/muesli-tests/meeting-capture-lifecycle-tests.swift` | Automated test | Runs a `RouteAwareMeetingMicRecorder` through pause and stop under the lifecycle |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/meeting-microphone.md`
- Origin: upstream

Related references:
- [start-stop-meeting.md](start-stop-meeting.md) - Starts and stops the meeting capture
- [microphone-recovery.md](microphone-recovery.md) - Recovers a microphone that stops delivering audio
