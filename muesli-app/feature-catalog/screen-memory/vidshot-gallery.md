---
title: "Vidshot gallery"
description: "The Vidshots screen lists saved captures and opens one with its video, narration transcript, frames and marks."
trigger_phrases:
  - "vidshot gallery"
  - "vidshots screen"
  - "saved vidshots"
  - "open a vidshot"
version: 1.0.0.0
---

# Vidshot gallery

## 1. OVERVIEW

The Vidshots screen lists saved captures and opens one with its video, narration transcript, frames and marks.

You open it from the "Vidshots" item in the sidebar. The detail view returns to "Vidshots" or to "Timeline" with the back button.

---

## 2. HOW IT WORKS

### List

`VidshotsPage` groups the saved captures by day and shows a row for each one. The "Start Vidshot" button sits at the top of the list. An empty list shows "No Vidshots yet" and the hint "Record a window or screen region to create a Vidshot."

### Detail

`FeedbackCaptureView` shows the title, the date and the duration for the selected capture. A "Media" picker switches between "Video" and "Audio" when both files exist. The "Narration" section shows the transcript and offers "Retry transcription" when narration has no transcript. "Frames and timestamps" lists each keyframe with its image and spoken text. Marks appear with a pencil symbol and their description.

### Actions

The copy buttons are "Context", "Image", "Video" and "Video + context files". A copy reports "Copied" or "Copy failed". The `load` function on `FeedbackCaptureView` collects unreadable files and the view reports them. "Delete…" asks "Delete this capture and all its files?" and removes the capture. "Show in Finder" reveals the saved bundle.

### Window

The window title is "Vidshot captures" when `FeedbackCaptureWindowController` opens the view in its own window.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/feedback-capture-view.swift` | Handler | line 10: FeedbackCaptureView renders one capture and its copy and delete actions |
| `native/muesli-native/sources/muesli-native-app/timeline-view.swift` | Handler | line 350: VidshotsPage lists captures by day and opens the selected detail |
| `native/muesli-native/sources/muesli-native-app/feedback-capture-window-controller.swift` | Handler | line 8: FeedbackCaptureWindowController opens the view in the "Vidshot captures" window |
| `native/muesli-native/sources/muesli-native-app/feedback-capture-controller.swift` | Handler | line 635: reload loads the records that the list and picker show |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/feedback-capture-finalizer-tests.swift` | Automated test | Calls FeedbackCaptureView.load to check missing and recovered media |
| `native/muesli-native/tests/muesli-tests/feedback-capture-lifecycle-tests.swift` | Automated test | Hosts FeedbackCaptureView and drives delete and processing states |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/vidshot-gallery.md`
- Origin: upstream

Related references:
- [vidshot-capture.md](vidshot-capture.md) - Vidshot capture
- [vidshot-annotation.md](vidshot-annotation.md) - Draw on a capture
