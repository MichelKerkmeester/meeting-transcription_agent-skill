---
title: "Double-tap dictation"
description: "Two quick taps of the dictation key start a hands-free session, and a later press stops it."
trigger_phrases:
  - "double-tap dictation"
  - "double tap dictation"
  - "hands-free mode"
  - "tap to stop dictation"
version: 1.0.0.0
---

# Double-tap dictation

## 1. OVERVIEW

Two quick taps of the dictation key start a hands-free session, and a later press stops it.

The user turns the gesture on in the "Shortcuts" screen in the "Hands-Free Mode" section.

---

## 2. HOW IT WORKS

`enableDoubleTapDictation` in `AppConfig` is on by default. The controller copies it to `doubleTapEnabled` on the dictation monitor and on the Quill and computer use monitors. On a bare modifier shortcut, the monitor remembers a short tap in `lastTapWasShort` and its time in `lastTapUpTime`. A second key down within `doubleTapWindow` sets `toggleActive` and calls `onToggleStart`.

The next key down while `toggleActive` stops the session through `onToggleStop`. A key release does not stop a toggle. Escape cancels the take. If the second press arrives after `doubleTapWindow`, the monitor arms a normal held session instead of a toggle.

The "Hands-Free Mode" section holds the `double_tap_dictation` switch. The setting label is "Double tap dictation". The section caption says that a double tap starts dictation for dictation, Quill and CUA, and that a second tap stops it. Turning the switch off removes the toggle gesture, so a short tap no longer starts a hands-free session.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2368: enableDoubleTapDictation stores the switch that the controller copies to each monitor |
| `native/muesli-native/sources/muesli-native-app/hotkey-monitor.swift` | Handler | Detects the second tap inside doubleTapWindow and runs the hands-free start and stop |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Applies enableDoubleTapDictation to the dictation, Quill and computer use monitors |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines the `double_tap_dictation` switch with the label "Double tap dictation" |
| `native/muesli-native/sources/muesli-native-app/shortcuts-view.swift` | Handler | Shows the "Hands-Free Mode" section with the double-tap switch |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Covers the double-tap window, the hands-free lifecycle and the window guard for bare modifiers |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/double-tap-dictation.md`
- Origin: upstream

Related references:
- [dictation-hotkey.md](dictation-hotkey.md) - The shortcut that runs dictation
- [press-to-toggle.md](press-to-toggle.md) - Press the shortcut to start and stop
