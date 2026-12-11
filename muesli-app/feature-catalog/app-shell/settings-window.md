---
title: "Settings window and panes"
description: "The Settings screen groups the app settings into panes that a person chooses from a picker."
trigger_phrases:
  - "settings window and panes"
  - "settings panes"
  - "settings screen"
  - "open settings"
version: 1.0.0.0
---

# Settings window and panes

## 1. OVERVIEW

The Settings screen groups the app settings into panes that a person chooses from a picker.

A person opens it with the "Settings…" menu item. It fills the dashboard window and does not open a separate window.

---

## 2. HOW IT WORKS

The screen shows a "Settings" page title and a picker over `SettingsPane.allCases`. The picker uses a segmented style, and `ViewThatFits` falls back to a menu style when the row does not fit. The pane titles are "General", "Dictations", "Meetings", "Appearance" and "Experimental".

The chosen pane lives in `selectedSettingsPane` of the app state. The view keeps its own copy of it, and `paneContent` switches on that copy. Changing the picker writes the pane back to app state, and a change from app state updates the picker. `showPermissionsSettings` selects the general pane and sets `requestsPermissionsSettings`, which scrolls to the permissions section.

### Panes

Each pane is a stack of `settingsSection` groups. "General" holds "Launch at login", "Open dashboard on launch", iCloud Sync, permissions, "Local storage" and "Data". "Appearance" holds the recording indicator and the appearance settings, including "Menu bar icon". "Dictations" holds transcription, cleanup, "App Formatting" and advanced rows. "Meetings" holds meeting context, notes, recording, export, notifications, calendars and advanced rows. "Experimental" holds Vidshot, Time Turner, Computer Use, Quill and Cotypist. The "Transcription" section of the "Meetings" pane also holds "Remember voices", "Name speakers automatically" and "Show live speaker names", after "Identify in-room speakers". "Remember voices" keeps one voice sample per speaker of a finished meeting. "Name speakers automatically" applies a name only when a voice clearly matches a known person, and "Show live speaker names" shows a provisional name on a system audio line while a meeting runs, and only when "Remember voices" is on at the start.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 99: SettingsView draws the pane picker, the selected pane content and the speaker rows of the "Transcription" section |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | line 174: add defines `speaker_voice_memory` with the label "Remember voices", plus `speaker_auto_naming` and `speaker_live_names` after it |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Places `SettingsView` in the dashboard window for the settings tab |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | Declares `SettingsPane` and `selectedSettingsPane` |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Opens the Settings screen and selects a pane for a permission request |
| `native/muesli-native/sources/muesli-native-app/preferences-window-controller.swift` | Handler | Opens the Settings screen through `openHistoryWindow` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-settings-tests.swift` | Automated test | Sets `selectedSettingsPane` and checks that a permissions request returns to the general pane |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/settings-window.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [launch-at-login.md](launch-at-login.md) - The login item switch in the General pane
- [menu-bar-menu.md](menu-bar-menu.md) - The menu that opens Settings
- [voice-memory.md](../meeting-recording/voice-memory.md) - The "Remember voices" setting that keeps the voice samples
