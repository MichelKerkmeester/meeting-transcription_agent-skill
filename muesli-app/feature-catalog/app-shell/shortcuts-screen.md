---
title: "Shortcuts screen"
description: "The Shortcuts screen shows the saved key for each dictation and feature action and records a new one when the user clicks Change."
trigger_phrases:
  - "shortcuts screen"
  - "change shortcut"
  - "dictation shortcut"
  - "hotkey settings"
version: 1.0.0.0
---

# Shortcuts screen

## 1. OVERVIEW

The Shortcuts screen shows the saved key for each dictation and feature action and records a new one when the user clicks Change.

A user meets it from the sidebar. A feature tour step can scroll the screen to the recording mode control or to the computer use shortcut.

---

## 2. HOW IT WORKS

The screen carries one card per feature: "Dictation", "Computer Use Command", "Quill", "Vidshot", "Meeting Recording" and "Hands-Free Mode". A shortcut card shows the current key on a badge and a "Change…" button next to it, plus a switch that turns the feature on or off. The "Hands-Free Mode" card holds only a switch.

Pressing "Change…" hands the next key press to `HotkeyShortcutRecorder` and the button then reads a prompt such as "Press shortcut…" or "Press a modifier and letter...". Esc cancels and keeps the saved key. A captured key shows "Saving…" until `applySetting` verifies the stored value. Any warning or error then appears next to that card.

The dictation card also holds a "Recording mode" menu for the `dictation_activation` setting and an "Activation delay" field in milliseconds. "Reset to Defaults" calls `resetShortcutDefaults`. The dictation, meeting recording, computer use and Quill cards each show a message from `PushToTalkEnablementPolicy` or `ShortcutFeatureEnablementPolicy` while the feature is enabled and the permissions it needs are missing.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/shortcuts-view.swift` | Handler | line 10: ShortcutsView declares the cards, the record and save path and the reset button |
| `native/muesli-native/sources/muesli-native-app/hotkey-shortcut-recorder.swift` | Shared | `HotkeyShortcutRecorder` captures the key press, reports a rejected chord and releases the capture |
| `native/muesli-native/sources/muesli-native-app/shortcut-assignment.swift` | Shared | `ShortcutAssignment` names each target with its setting id and its stored key |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `applySetting` verifies and stores a captured shortcut. `resetShortcutDefaults` restores the defaults |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/hotkey-shortcut-recorder-tests.swift` | Automated test | Checks that the recorder takes a chord, rejects a bare modifier and cancels without saving |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/shortcuts-screen.md`
- Origin: upstream

Related references:
- [settings-window.md](settings-window.md) - The other place where settings controls live
- [permissions.md](permissions.md) - The access these switches report as missing
