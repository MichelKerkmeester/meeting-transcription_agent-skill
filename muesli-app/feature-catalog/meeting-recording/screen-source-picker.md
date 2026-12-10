---
title: "Choose the screen to record"
description: "A meeting screen recording starts only after the user picks a window or a display in a confirmation sheet."
trigger_phrases:
  - "choose the screen to record"
  - "screen source picker"
  - "record screen"
  - "record a meeting window"
version: 1.0.0.0
---

# Choose the screen to record

## 1. OVERVIEW

A meeting screen recording starts only after the user picks a window or a display in a confirmation sheet.

A user meets this sheet after pressing "Record Screen…" in a meeting that is already recording.

---

## 2. HOW IT WORKS

`startMeetingScreenRecording` returns unless an active meeting session exists and is not paused. It asks for the window that presents the meeting and hands the work to `requestRecording`, which stops when a recording already runs, when preparation is in flight or when finalization is in flight.

`requestRecording` checks screen capture access and asks for it through `FeaturePermission` when the check fails. It then reads the shareable content and builds one `MeetingScreenSource` per eligible window and per display. A window is listed when it belongs to another process, sits on the ordinary window layer, is larger than a minimum width and height and belongs to an app that runs with a regular activation policy. A display is listed with its width and height as subtitle. The sheet is titled "Record meeting screen" and holds `MeetingScreenSourcePicker`.

The picker shows the heading "Choose what to record" and the segmented control "Source" with the choices "Windows" and "Entire displays". Each card renders a thumbnail through `SCScreenshotManager`. A card whose capture fails shows the label "Preview unavailable". The toggle "Play ‘This meeting is being recorded’" arms a bundled announcement sound. "Cancel" passes no source, and "Record Screen" stays disabled until a card is selected. A change of the segmented control clears the selection, and an empty list shows "No available windows. Choose an entire display instead.". After the choice, the filter and the source name are stored and the announcement plays when the toggle is on. If the sound cannot play, a message asks the user to notify the participants by hand and the recording continues.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-screen-source-picker.swift` | Handler | line 19: MeetingScreenSourcePicker lays out the source grid, the announcement toggle and the two buttons |
| `native/muesli-native/sources/muesli-native-app/visual-memory-controller.swift` | Handler | line 261: requestRecording builds the sources and presents the sheet before any capture starts |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 8230: startMeetingScreenRecording checks the active meeting and starts the request |
| `native/muesli-native/sources/muesli-native-app/meeting-media-view.swift` | Handler | line 8: MeetingMediaView offers the "Record Screen…" button and the "Review permissions" action |

### Validation And Tests

No test file names the symbols of this feature.

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/screen-source-picker.md`
- Origin: upstream

Related references:
- [screen-recording.md](screen-recording.md) - Screen recording of a meeting
- [start-stop-meeting.md](start-stop-meeting.md) - Start and stop a meeting recording
