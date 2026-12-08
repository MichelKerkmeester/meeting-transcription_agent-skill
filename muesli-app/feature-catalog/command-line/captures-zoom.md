---
title: "Render a capture span"
description: "The captures zoom command renders a bounded span of one Vidshot capture into new frames and a contact sheet."
trigger_phrases:
  - "render a capture span"
  - "muesli-cli captures zoom"
  - "vidshot zoom"
  - "render capture frames with narration"
version: 1.0.0.0
---

# Render a capture span (muesli-cli captures zoom)

## 1. OVERVIEW

The captures zoom command renders a bounded span of one Vidshot capture into new frames and a contact sheet.

A caller uses it to pull a short passage out of a recording, such as the span around one mark, and to read the narration that falls inside that span.

---

## 2. HOW IT WORKS

`muesli-cli captures zoom` takes a capture ID and exactly one selector: `--at` or `--mark`. `FeedbackCaptureContext.validateZoomSelector` rejects a call with both selectors or with neither one. `--at` takes an M:SS timestamp and pads the span by two seconds on each side. `--mark` takes the number N of the mark `mN` and pads by one second. The capture must hold an available video file, so a capture without one fails before any rendering.

`FeedbackCaptureRenderer.zoom` refuses a capture that is still `recording` or `processing`. `FeedbackCaptureContext.zoom` keeps at most six frames and records each mark or click it leaves out as a failure.

The render writes each frame and a contact sheet into a new directory under `zoom` inside the capture bundle. The directory is created with owner-only permissions and is removed when the render fails or is cancelled. The payload holds `t0`, `t1`, `contactSheet`, `frames`, `words`, `said`, `estimated`, `missing` and `failures`. A cancelled render becomes an input error with the message "Vidshot zoom was cancelled."

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/captures-command.swift` | Handler | line 288: CapturesZoomCommand declares the selector options and calls the reader's `zoom`, which writes the zoom artifacts |
| `native/muesli-native/sources/muesli-core/feedback-capture-context.swift` | Shared | Validates the selector, pads the span and selects the frames |
| `native/muesli-native/sources/muesli-native-app/feedback-capture-renderer.swift` | Shared | Decodes the video and produces the frames and the contact sheet |
| `native/muesli-native/sources/muesli-core/feedback-capture-store.swift` | Shared | Resolves the bundle and media paths and guards the zoom directory |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/captures-cli-tests.swift` | Automated test | Runs zoom on fixtures and checks the span bounds, the frame limit, the private directory, the cancellation error and a capture deleted during rendering |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/captures-zoom.md`
- Origin: upstream

Related references:
- [captures-frames.md](captures-frames.md) - Reads the screenshots a capture saved
- [captures-get.md](captures-get.md) - Reads one capture summary and its paths
