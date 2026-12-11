---
title: "Vidshot capture"
description: "Vidshot records a selected window or screen region with microphone narration and keeps the recording as a saved capture."
trigger_phrases:
  - "vidshot capture"
  - "start vidshot"
  - "record a window"
  - "record screen region"
version: 1.0.0.0
---

# Vidshot capture

## 1. OVERVIEW

Vidshot records a selected window or screen region with microphone narration and keeps the recording as a saved capture.

You start one from the Vidshots screen, from the Vidshot section in Experimental settings or from the "Start Vidshot" item in the menu bar.

---

## 2. HOW IT WORKS

### Start

`toggleFeedbackCapture` refuses to start when `enableFeedbackCapture` is off or when another audio activity is running, such as a meeting, Quill, computer use or dictation. `FeedbackCaptureController` checks Screen Recording, Microphone, Accessibility and Input Monitoring when a capture starts. `FeedbackCapturePicker` then dims each screen and shows a hint to drag a region, click a window or press Esc to cancel. A drag selects a region and a click selects a window.

### Record

While the capture runs, the app writes `recording.mp4`, `narration.wav` and `events.jsonl` inside a bundle owned by `FeedbackCaptureStore`. `FeedbackCaptureAttempt` records the first video frame and the microphone start frame, taken at the start signal or at the first sample block, then aligns their clocks. The recording indicator shows "Preparing Vidshot" and then the elapsed time.

### Finish

`finish` stops admission and processes the capture. `FeedbackCaptureAdmission` ends a capture through `mustFinish` when the display geometry changes or the time limit passes. When processing completes, muesli shows a "Vidshot ready" or "Vidshot needs attention" notification. The menu bar item switches between "Start Vidshot" and "Finish Vidshot".

### Settings

The "Enable Vidshot" toggle turns the feature on. "Draw modifier" chooses the modifier key for drawing during a capture.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/feedback-capture-controller.swift` | Handler | line 244: FeedbackCaptureController starts, tracks and finishes a capture attempt |
| `native/muesli-native/sources/muesli-native-app/feedback-capture-picker.swift` | Handler | line 25: FeedbackCapturePicker draws the selection surface for a window or region |
| `native/muesli-native/sources/muesli-native-app/feedback-capture-pill-state.swift` | Shared | line 7: FeedbackCapturePillState holds the recording status labels |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 680: toggleFeedbackCapture gates the start and finish actions |
| `native/muesli-native/sources/muesli-core/feedback-capture-store.swift` | Shared | line 12: FeedbackCaptureStore keeps each capture bundle and its media |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 2349: experimentalSettingsPane shows the Vidshot section |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2327: enableFeedbackCapture stores the on or off flag |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/feedback-capture-lifecycle-tests.swift` | Automated test | Drives FeedbackCaptureController through selection, recording and finish paths |
| `native/muesli-native/tests/muesli-tests/feedback-capture-finalizer-tests.swift` | Automated test | Checks completion states and finalizer stages after a capture ends |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/vidshot-capture.md`
- Origin: upstream

Related references:
- [vidshot-gallery.md](vidshot-gallery.md) - Vidshot gallery
- [vidshot-annotation.md](vidshot-annotation.md) - Draw on a capture
