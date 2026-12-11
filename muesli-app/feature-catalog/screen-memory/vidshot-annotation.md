---
title: "Draw on a capture"
description: "During a Vidshot, with the Draw modifier held, a short click leaves a numbered pin and a drag draws ink on the captured screen."
trigger_phrases:
  - "draw on a capture"
  - "vidshot annotation"
  - "draw modifier"
  - "annotate a vidshot"
version: 1.0.0.0
---

# Draw on a capture

## 1. OVERVIEW

During a Vidshot, with the Draw modifier held, a short click leaves a numbered pin and a drag draws ink on the captured screen.

You use it over the window or region that the Vidshot records.

---

## 2. HOW IT WORKS

### Draw

`FeedbackCaptureInputMonitor` samples the pointer and sends each point to `FeedbackCaptureInk`. Ink starts after you release the chosen modifier once and then hold it alone while you drag. `FeedbackCaptureInk` drops a stroke that stays below its 6 point minimum.

### Overlay

`FeedbackCaptureInkOverlay` puts a click-through panel on every screen and draws the ink inside the capture bounds. A stroke stays for 650 ms and then fades until 1300 ms. A pin disappears after 350 ms. The `marks` function on `FeedbackCaptureInk` groups strokes that follow each other within 1200 ms into marks of up to six strokes.

### Pins and undo

The `pointer` function on `FeedbackCaptureInk` leaves a numbered pin when a click moves less than 12 points within 1000 ms. `FeedbackCaptureInputMonitor` handles Command-Z and removes the last stroke. The "Draw modifier" menu picks Shift, Option, Control or Fn and `feedbackCaptureDrawModifier` stores the choice. The saved capture keeps the strokes and marks.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/feedback-capture-ink-overlay.swift` | Handler | line 8: FeedbackCaptureInkOverlay draws fading strokes and pins on every screen |
| `native/muesli-native/sources/muesli-native-app/feedback-capture-input-monitor.swift` | Handler | line 66: FeedbackCaptureInputMonitor samples the pointer, forwards ink and handles undo |
| `native/muesli-native/sources/muesli-core/feedback-capture-ink.swift` | Shared | line 57: FeedbackCaptureInk converts pointer samples into strokes and pins |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2294: feedbackCaptureDrawModifier stores the selected modifier |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | registers the "Draw modifier" choices for Shift, Option, Control and Fn |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/feedback-capture-ink-tests.swift` | Automated test | Covers arming, strokes, pins, marks and overlay fading |
| `native/muesli-native/tests/muesli-tests/feedback-capture-renderer-tests.swift` | Automated test | Uses FeedbackCaptureInk.marks in zoom and render checks |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/vidshot-annotation.md`
- Origin: upstream

Related references:
- [vidshot-capture.md](vidshot-capture.md) - Vidshot capture
- [vidshot-gallery.md](vidshot-gallery.md) - Vidshot gallery
