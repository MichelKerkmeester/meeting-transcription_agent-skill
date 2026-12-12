---
title: "Pause and resume a recording"
description: "The Pause control holds the meeting recording without ending it and the same control resumes capture."
trigger_phrases:
  - "pause and resume a recording"
  - "pause meeting recording"
  - "resume meeting recording"
  - "pause recording"
version: 1.0.0.0
---

# Pause and resume a recording

## 1. OVERVIEW

The Pause control holds the meeting recording without ending it and the same control resumes capture.

The control sits in the floating transcript panel and in the compact quick notes header while a meeting records, and a meeting page lists it as "Pause recording" or "Resume recording" in its Command-K panel, with the header tag turning amber and reading "Paused". A paused meeting keeps its row and its live transcript.

---

## 2. HOW IT WORKS

`RecordingPauseButton` shows "Pause" with `pause.fill` during a recording. While the meeting is paused it shows "Resume" with `play.fill` and the primary button style. The control and the panel entry are disabled when no meeting records.

The button calls `toggleMeetingRecordingPause`. `pauseMeetingRecording` requires a session that records, is not paused and is not stopping. It calls `pause` on `activeMeetingSession`, sets the indicator to paused and reports "Meeting paused" in the status bar. Inside `MeetingSession`, `pause` sets `captureLifecycle` to paused with a boundary. At the boundary the session flushes the streaming microphone, rotates the microphone and system chunks, marks a pause boundary in the retained recording, resets the AEC and suspends the streaming partial sessions. Resume restores the partial sessions.

A pause also calls `setMeetingPaused` on the visual memory controller with true, which closes the current screen clip when a screen recording runs. Resume starts a new clip in that case.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/recording-pause-button.swift` | Handler | line 7: RecordingPauseButton swaps the Pause and Resume labels |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | line 1675: pauseResumeRecordingButton wires the header control to the controller |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 8347: toggleMeetingRecordingPause picks pause or resume |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Shared | line 718: pause runs the capture boundary and suspends partials |
| `native/muesli-native/sources/muesli-native-app/visual-memory-controller.swift` | Handler | line 448: setMeetingPaused closes or reopens the screen clip |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/recording-ux-tests.swift` | Automated test | Checks that the Pause and Stop controls keep single-line labels under narrow widths |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/pause-resume-recording.md`
- Origin: upstream

Related references:
- [start-stop-meeting.md](start-stop-meeting.md) - Starts and stops the meeting capture
- [floating-transcript.md](floating-transcript.md) - Shows the transcript with a pause control beside the indicator
