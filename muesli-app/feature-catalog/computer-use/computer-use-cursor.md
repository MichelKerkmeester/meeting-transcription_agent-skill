---
title: "Cursor overlay"
description: "The cursor overlay holds the shared marker for a computer use action and lets the floating indicator decide when to show it."
trigger_phrases:
  - "cursor overlay"
  - "computer use cursor"
  - "where is muesli clicking"
  - "muesli pointer marker"
version: 1.0.0.0
---

# Cursor overlay

## 1. OVERVIEW

The cursor overlay holds the shared marker for a computer use action and lets the floating indicator decide when to show it.

With the floating indicator, a person sees the marker only when it is idle and no Stop control is active. During a stoppable run the transcript and Stop control stay in place.

---

## 2. HOW IT WORKS

`ComputerUseCursorOverlay` holds the shared marker. `ComputerUseToolExecutor` calls its `show` method with an element frame or a screenshot coordinate for an element click, a point click, a drag, an element scroll, a pointer move and a text field focus. For the scroll, the pointer move and the focus the marker appears after the action.

When the floating indicator is attached, `show` passes the point and label to `showComputerUseCursor`. That method returns without a marker unless the indicator is idle, no cancellation control is active and no Quill answer is open. A computer use run sets a cancellation control, so the stationary transcript and the Stop control remain. With a notch indicator and no cancellation control, it shows the label as the notch status, or "Computer use" when no label came.

When no indicator is attached, the overlay uses a fallback borderless panel at the point. The panel ignores mouse events. The view draws a blue ring around a white center. The panel hides itself after a delay. The controller calls `hideComputerUseCursor` on the indicator when a run ends.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/computer-use-cursor-overlay.swift` | Handler | line 7: ComputerUseCursorOverlay places the marker at a point and hides the fallback panel after a delay. |
| `native/muesli-native/sources/muesli-native-app/computer-use-executor.swift` | Handler | Calls the overlay for the pointer and element actions. |
| `native/muesli-native/sources/muesli-native-app/floating-indicator-controller.swift` | Handler | Shows the marker in the floating pill or the label as the notch status, with "Computer use" as the fallback, and keeps the Stop control in place. |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Attaches the indicator and hides its marker when a run ends. |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-planner-tests.swift` | Automated test | Checks that the cursor marker does not replace the stationary Stop control during a run. |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/computer-use-cursor.md`
- Origin: upstream

Related references:
- [computer-use-agent.md](computer-use-agent.md) - The run that drives the marker.
- [computer-use-tools.md](computer-use-tools.md) - The actions that show the marker.
