---
title: "Insert dictated text"
description: "The finished transcript is staged on the clipboard, pasted into the frontmost app and the previous clipboard contents are restored."
trigger_phrases:
  - "insert dictated text"
  - "dictation paste"
  - "paste at the cursor"
  - "paste shortcut"
version: 1.0.0.0
---

# Insert dictated text

## 1. OVERVIEW

The finished transcript is staged on the clipboard, pasted into the frontmost app and the previous clipboard contents are restored.

The user finishes a dictation in a notes app or another text field and the app inserts the text at the cursor.

---

## 2. HOW IT WORKS

When the user stops a dictation, `completeDictationPaste` calls `paste` in `PasteController` with the final text and `appendDictationSentenceSpace` set to true. `paste` saves the current clipboard, writes the transcript to the general pasteboard, sends the paste chord and restores the previous clipboard after `clipboardRestoreDelay`. The restore is skipped when the clipboard changed in between, and content that an app renders on demand may come back in part.

The paste chord comes from `PasteShortcut`. "Automatic (⌘V)" resolves Command and the key that types "v" in the current keyboard layout. A custom chord is used as recorded. `simulatePaste` posts the chord as a synthetic key event that Muesli marks.

If the clipboard write fails or another app takes the clipboard before dispatch, the app sends no paste. The app still saves the transcript to History when privacy mode allows it. It then shows the warning "Dictation wasn't pasted. Find it in History." When the paste is dispatched, the same completion saves the prepared text and starts dictionary correction monitoring if it is enabled. The "Paste shortcut" row in the "Dictations" screen selects the automatic chord or starts the recording of a custom chord.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/paste-controller.swift` | Shared | line 9: PasteController stages the text, dispatches the paste chord and restores the clipboard |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 14565: completeDictationPaste calls the paste and saves or warns after the clipboard settles |
| `native/muesli-native/sources/muesli-native-app/paste-shortcut.swift` | Shared | Defines PasteShortcut and resolves the automatic Command-V chord for the current layout |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines the `paste_shortcut` menu with the label "Paste shortcut" |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Paste shortcut" row in the "Advanced" section of the "Dictations" screen |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores `pasteShortcut` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/paste-controller-tests.swift` | Automated test | Covers clipboard-preserving paste, keyboard simulation and clipboard restoration |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/dictation-paste.md`
- Origin: upstream

Related references:
- [dictation-hotkey.md](dictation-hotkey.md) - The shortcut that runs dictation
- [streaming-dictation.md](streaming-dictation.md) - Text at the cursor from a streaming model
