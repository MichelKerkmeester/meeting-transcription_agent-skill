---
title: "Start and stop a meeting recording"
description: "muesli records a meeting from the microphone and the system audio and stops capture when the recording ends."
trigger_phrases:
  - "start and stop a meeting recording"
  - "start meeting recording"
  - "stop meeting recording"
  - "record a meeting"
version: 1.0.0.0
---

# Start and stop a meeting recording

## 1. OVERVIEW

muesli records a meeting from the microphone and the system audio and stops capture when the recording ends.

A user starts a recording from the "Start Meeting Recording" status bar menu item or from a hotkey. The meeting header shows "Stop" while capture runs. The status bar menu offers "Stop Meeting Recording".

---

## 2. HOW IT WORKS

### Start

`startMeetingRecording` creates a live meeting row and installs a `MeetingSession`. It then schedules the start. `startMeetingCapture` preloads the selected transcription backend and then starts the session.

The session `start` prepares the realtime audio pipeline and the retained recording writer, then starts capture through `MeetingCaptureLifecycle`. The lifecycle prepares the microphone and starts the system audio recorder. It then starts the microphone. `MeetingCapturePhase` moves from `preparing` to `capturing` when all three stages finish.

A failed stage requests a stop with the error. A start that passes the 20 second default of `start` also requests a stop with the `StartError` case `timedOut`. Its message reads "The audio device did not finish starting. muesli is releasing capture before another recording can start."

### Stop

Stopping sets the phase to `stopping`. The microphone and the system audio driver stop independently. `MeetingCaptureShutdown` applies a 12 second deadline through `stop`. When both drivers return, `onQuiesced` sets the phase to `stopped`. The stop continues when the drivers have returned or the deadline has passed, and the controller then transcribes the captured audio and persists the meeting.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-capture-lifecycle.swift` | Shared | line 23: MeetingCaptureLifecycle owns the capture lifetime and orders the two drivers |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Shared | line 441: start prepares the audio pipeline and calls the lifecycle |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 8457: startMeetingRecording creates the live meeting and installs capture |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 1740: stopRecordingButton sends the "Stop" control to the controller |
| `native/muesli-native/sources/muesli-native-app/meeting-capture-shutdown.swift` | Shared | line 9: MeetingCaptureShutdown runs both driver stops under one deadline |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-capture-lifecycle-tests.swift` | Automated test | Exercises start, pause and stop on `MeetingCaptureLifecycle` |
| `native/muesli-native/tests/muesli-tests/meeting-capture-shutdown-tests.swift` | Automated test | Checks that each driver stops independently under `MeetingCaptureShutdown` |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/start-stop-meeting.md`
- Origin: upstream

Related references:
- [pause-resume-recording.md](pause-resume-recording.md) - Pauses and resumes capture without ending the meeting
- [meeting-microphone.md](meeting-microphone.md) - Records the microphone input for the meeting
