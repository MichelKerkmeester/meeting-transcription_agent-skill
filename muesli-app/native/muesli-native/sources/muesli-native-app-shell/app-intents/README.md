---
title: "App Intents: Shortcuts Entry Points"
description: "This folder holds the App Intents that start and stop dictation and meeting recordings and read the latest dictation text or meeting notes."
trigger_phrases:
  - "app intents folder"
  - "muesli shortcuts"
  - "start meeting intent"
  - "last dictation intent"
version: 1.0.0.0
---

# App Intents: Shortcuts Entry Points

---

## 1. OVERVIEW

`app-intents/` holds the App Intents that expose muesli dictation and meeting actions to Shortcuts and Siri. Each intent is a struct that conforms to `AppIntent`. `MuesliAppShortcuts` lists each intent with the phrases that invoke it. The package manifest builds the folder as part of the MuesliNativeAppShell executable target, which depends on `MuesliNativeApp`.

The start and stop intents set `openAppWhenRun` and call `MuesliShortcutsRuntime.waitForController()` before they touch `MuesliController`. The read intents skip the controller and open a `DictationStore` through `MuesliShortcutsStore.open()`, so they return saved text even while muesli is closed.

---

## 2. KEY FILES

| File | Responsibility |
| --- | --- |
| `get-last-dictation-intent.swift` | Returns the `rawText` of the newest dictation or throws `MuesliShortcutsError.noDictations`. |
| `get-last-meeting-intent.swift` | Reads the recent meetings, skips ones still recording or processing and returns the first non-empty notes or transcript. |
| `muesli-app-shortcuts.swift` | Defines `MuesliAppShortcuts`, which pairs each intent with phrases, a short title and a system image. |
| `muesli-shortcuts-error.swift` | Defines `MuesliShortcutsError` with the cases `noDictations`, `noMeetings` and `notRunning`, plus the localized string for each case. |
| `muesli-shortcuts-runtime.swift` | Waits on the main actor for `MuesliController.current` and throws `MuesliShortcutsError.notRunning` when the wait runs out. |
| `muesli-shortcuts-store.swift` | Opens a `DictationStore` at the database URL built from `AppIdentity.supportDirectoryURL` and runs `migrateIfNeeded()` before use. |
| `start-dictation-intent.swift` | Calls `startDictationForShortcuts()` after `waitForController()` and returns the result. |
| `start-meeting-intent.swift` | Declares a title parameter, calls `startMeetingRecordingForShortcuts` with it after `waitForController()` and returns the result. |
| `stop-dictation-intent.swift` | Calls `stopDictationForShortcuts()` after `waitForController()` and returns the result. |
| `stop-meeting-intent.swift` | Calls `stopMeetingRecordingForShortcuts()` after `waitForController()` and returns the result. |

---

## 3. RELATED

- [muesli-native-app-shell README](../README.md): the folder above.
- [ARCHITECTURE.md](../../../../../ARCHITECTURE.md): the app architecture document.
- [fork README](../../../../../fork/README.md): section 3 holds the test gate command.
