---
title: "Custom paste shortcut"
description: "The paste shortcut control records the keyboard chord that muesli sends to paste text and saves it as the paste shortcut."
trigger_phrases:
  - "custom paste shortcut"
  - "record custom shortcut"
  - "paste shortcut"
  - "automatic command v paste"
version: 1.0.0.0
---

# Custom paste shortcut

## 1. OVERVIEW

The paste shortcut control records the keyboard chord that muesli sends to paste text and saves it as the paste shortcut.

A user meets it in Settings, and the chord it records is the one muesli sends when it pastes.

---

## 2. HOW IT WORKS

Settings lists a "Paste shortcut" row. The menu offers "Automatic (⌘V)" and, when a custom chord is already saved, that chord. The last choice is "Record custom shortcut…", which hands the work to `PasteShortcutRecorder`.

The recorder asks for "Press a modifier + key. Escape cancels." A chord is kept only after the key and the modifier are released, and `supportedModifiers` on `PasteKeyChord` limits the modifiers to Command, Control, Option and Shift. Caps Lock and Fn flags are not part of a saved chord, and a modifier key code is refused. The recorder also stops when muesli resigns active, when the settings window loses key focus, when dictation leaves idle or when a meeting starts or records. `paste-shortcut-control.swift` ends the attempt after 30 seconds.

A chord that already activates another muesli feature is refused with "That shortcut activates another muesli feature. Choose a different chord." A free chord is committed through `updatePasteShortcut` and stored as the `custom` case of `PasteShortcut`. With the `automatic` case, `resolve` in `PasteKeyboardLayout` finds the key that types "v" under Command in the current input layout at dispatch time and falls back to the ASCII-capable layout. No global hotkey is registered for the chord.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/paste-shortcut-control.swift` | Handler | line 120: PasteShortcutControl draws the menu, the capture state and the messages |
| `native/muesli-native/sources/muesli-native-app/paste-shortcut.swift` | Shared | `PasteShortcut`, `PasteKeyChord` and `PasteKeyboardLayout` hold the saved chord and resolve the automatic key |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | The `paste_shortcut` definition selects Automatic or the saved chord |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/paste-shortcut-tests.swift` | Automated test | Checks `PasteKeyboardLayout.commandChord` mapping and the pop-up built from "Automatic (⌘V)" |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/custom-paste-shortcut.md`
- Origin: upstream

Related references:
- [dictation-paste.md](dictation-paste.md) - Insert dictated text
- [dictation-hotkey.md](dictation-hotkey.md) - Dictation hotkey
