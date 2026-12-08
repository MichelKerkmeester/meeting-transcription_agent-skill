---
title: "Notch recording indicator"
description: "The notch surface shows dictation and meeting activity around the camera notch and reports outcomes beside it."
trigger_phrases:
  - "notch recording indicator"
  - "notch indicator"
  - "activity around the camera notch"
  - "recording indicator style notch"
version: 1.0.0.0
---

# Notch recording indicator

## 1. OVERVIEW

The notch surface shows dictation and meeting activity around the camera notch and reports outcomes beside it.

The user meets it on a display with a camera housing after choosing the Notch style for the recording indicator.

---

## 2. HOW IT WORKS

`NotchIndicatorController` owns presentation only. Recording and meeting state stay in the controller that drives it, and `show` receives that state as `recording`, `paused`, `meeting`, `handsFree`, `active`, `icon` and `accent`. `resolve` in `NotchIndicatorGeometry` builds the wings from the left and right auxiliary top areas and needs matching top edges and a cutout narrower than half the screen. `presentation` places a bar at the screen top when no camera housing resolves. `rightWingWidth` shortens the right wing to leave room for the menu bar.

`NotchStatus` selects the kind of message: loading, warning, success or cursor. `NotchOutcome` maps a result to the titles "Done", "Needs input" and "Failed", and `duration` keeps "Needs input" open while "Done" and "Failed" dismiss themselves. `NotchToolResult` bounds each computer use summary to 180 characters. `amplitude` in `NotchWaveformLevel` turns the recorded level into a bar height. `NotchActivityVisibility` keeps the panel alive while the activity is active or still dismissing.

Settings lists "Recording indicator style" and writes the `notch` case of `RecordingIndicatorStyle`, which sets `indicatorAnchor` to notch and calls `refreshIndicatorVisibility`. `refreshNotchFeedbackPlacement` in the floating controller hands a message back to the floating pill when the current display loses its housing. When the meeting transcript is enabled during a recording, hovering the notch opens the transcript and leaving it closes the transcript after a short delay.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/notch-indicator-controller.swift` | Handler | line 183: NotchIndicatorController owns the notch panel, its geometry, its statuses and its outcomes |
| `native/muesli-native/sources/muesli-native-app/floating-indicator-controller.swift` | Handler | Feeds the notch surface from the dictation state and takes messages back through `refreshNotchFeedbackPlacement` |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | The `indicator_style` definition selects the notch presentation |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/notch-indicator-tests.swift` | Automated test | Checks geometry resolution, notch notices and pointer behavior for `NotchIndicatorController` |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/notch-indicator.md`
- Origin: upstream

Related references:
- [floating-indicator.md](floating-indicator.md) - Floating recording indicator
- [indicator-style.md](indicator-style.md) - Recording indicator style
