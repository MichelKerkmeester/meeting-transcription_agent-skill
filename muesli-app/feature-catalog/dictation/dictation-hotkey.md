---
title: "Dictation hotkey"
description: "A keyboard shortcut that the app listens for system-wide starts and stops dictation, using the recording mode saved in Settings."
trigger_phrases:
  - "dictation hotkey"
  - "dictation shortcut"
  - "start dictation with a key"
  - "activation delay"
version: 1.0.0.0
---

# Dictation hotkey

## 1. OVERVIEW

A keyboard shortcut that the app listens for system-wide starts and stops dictation, using the recording mode saved in Settings.

The user sets the shortcut in the "Shortcuts" screen and then uses it in other apps and in Muesli's own text fields.

---

## 2. HOW IT WORKS

`HotkeyMonitor` installs a global event monitor and a local event monitor for `.flagsChanged`, `.keyDown` and `.keyUp` events. On a bare modifier shortcut, when the configured key goes down, the monitor marks the session armed and calls `onArm`. It calls `onPrepare` after a prepare delay that is shorter than the activation delay, and `onStart` after the activation delay. A release while the take is preparing calls `onCancel`. A release while it records calls `onStop`.

The "Dictation" section of the "Shortcuts" screen shows the current shortcut and a "Change…" button. When push to talk is on and the mode is not toggle, the section also shows an "Activation delay" field. The field writes `hotkeyTriggerThresholdMS`, which `clampedMilliseconds` from `HotkeyTriggerTiming` keeps between `minThresholdMilliseconds` and `maxThresholdMilliseconds`. Escape cancels a take that is preparing or recording. The monitor ignores the key events that Muesli marks as synthetic, so its own paste or typing does not cancel a take.

The controller starts the monitor with the saved `dictationHotkey` through `startDictationHotkeyMonitorIfNeeded`. On this path the monitor runs only when onboarding is complete, the `PushToTalkEnablementPolicy` permission profile is satisfied and `enablePushToTalk` is on. In every other case the controller stops the monitor. The dictation test of onboarding starts the monitor itself through `startHotkeyMonitor`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/hotkey-monitor.swift` | Handler | line 108: HotkeyMonitor installs the event monitors and runs the hold and toggle gestures |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 10888: startDictationHotkeyMonitorIfNeeded applies the saved shortcut and starts the monitor when the gate allows it |
| `native/muesli-native/sources/muesli-native-app/shortcuts-view.swift` | Handler | Provides the "Dictation" section with the shortcut badge, the "Change…" button and the "Activation delay" field |
| `native/muesli-native/sources/muesli-native-app/push-to-talk-enablement-policy.swift` | Shared | Decides whether the dictation monitor may start |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores `dictationHotkey` and `hotkeyTriggerThresholdMS`, and declares the default shortcut as the Right Option key |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Covers the hold, toggle and double-tap gestures and the trigger timing clamp |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/dictation-hotkey.md`
- Origin: upstream

Related references:
- [push-to-talk.md](push-to-talk.md) - Hold the shortcut to record
- [press-to-toggle.md](press-to-toggle.md) - Press the shortcut to start and stop
