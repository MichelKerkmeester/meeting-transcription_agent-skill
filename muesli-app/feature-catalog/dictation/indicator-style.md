---
title: "Recording indicator style"
description: "The recording indicator style chooses between the classic floating pill, the minimal style and the notch surface."
trigger_phrases:
  - "recording indicator style"
  - "classic floating pill"
  - "minimal indicator"
  - "indicator style notch"
version: 1.0.0.0
---

# Recording indicator style

## 1. OVERVIEW

The recording indicator style chooses between the classic floating pill, the minimal style and the notch surface.

The user meets it in Settings as the "Recording indicator style" row, and each style carries a preview of the indicator at rest and while recording.

---

## 2. HOW IT WORKS

`RecordingIndicatorStyle` has three cases: `classic`, `minimal` and `notch`. `title` capitalizes the raw value, so the cards read "Classic", "Minimal" and "Notch". `description` holds "A compact floating capsule.", "A quiet bar until you need it." and "Activity around your camera notch."

`recordingIndicatorStyle` on `AppConfig` reads the saved pair and returns notch when `indicatorAnchor` is notch, minimal when `indicatorHoverStyle` is shortcutPill, and classic otherwise. `selectRecordingIndicatorStyle` writes the pair back. Choosing notch stores the previous floating anchor in `savedFloatingIndicatorAnchor`, and leaving notch restores that anchor or falls back to top center.

`RecordingIndicatorStylePicker` draws one button per style with a `RecordingIndicatorPreview`, a filled or empty circle, the title and the description. The preview draws the resting mark with `MenuBarIconRenderer.make(choice: "muesli")`. Settings lists "Recording indicator style" with the choices "Classic floating pill", "Minimal" and "Notch", reads the current style and reports "Finish the capture before changing the recording indicator." while a feedback capture owns the microphone. The "Floating indicator position" row is unavailable while the style is notch, with the message "Switch to a floating indicator before changing its position."

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/recording-indicator-style-picker.swift` | Handler | line 6: RecordingIndicatorStyle names the three styles, their labels and their descriptions |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | The `indicator_style` and `indicator_position` definitions save the choice and refresh visibility |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/recording-indicator-style-tests.swift` | Automated test | Renders `RecordingIndicatorStylePicker` and checks `selectRecordingIndicatorStyle` round trips and the legacy style mapping |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/indicator-style.md`
- Origin: upstream

Related references:
- [floating-indicator.md](floating-indicator.md) - Floating recording indicator
- [notch-indicator.md](notch-indicator.md) - Notch recording indicator
