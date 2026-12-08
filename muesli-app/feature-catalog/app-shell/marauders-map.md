---
title: "Marauder's Map countdown"
description: "After a dictation speaks the activation phrase the countdown plays a chosen clip in the seconds before a calendar meeting starts and shows the remaining time in the menu bar."
trigger_phrases:
  - "marauder's map countdown"
  - "mischief managed"
  - "meeting countdown audio"
  - "i solemnly swear"
  - "countdown clip before a meeting"
version: 1.0.0.0
---

# Marauder's Map countdown

## 1. OVERVIEW

After a dictation speaks the activation phrase the countdown plays a chosen clip in the seconds before a calendar meeting starts and shows the remaining time in the menu bar.

A user unlocks it by dictating the phrase, then hears the clip before each joinable meeting. The clip and the reset live in the Appearance settings pane.

---

## 2. HOW IT WORKS

### Unlocking

When a finished dictation is delivered, `checkMaraudersMapActivation` passes the cleaned text to `MaraudersMapDetector.containsActivationPhrase`. The detector lowercases the text, removes punctuation and looks for one of its `canonicalPhrases`, so the spoken phrase matches with the word "that" or without it. A match sets `maraudersMapUnlocked` in the config, plays the unlock sound, shows the warning "Mischief Managed" and starts the monitoring.

### The countdown

`startMaraudersMapMonitoring` creates a `MaraudersMapCountdownController` and hands it the next joinable meeting from `appState.upcomingCalendarEvents`, with hidden events left out. While no countdown runs the controller polls the event with a 5 second `Timer`. When `pollCheck` sees a meeting that starts in 35 seconds or less it plays the chosen clip with `playMaraudersMapClip` and ticks every second. Each tick writes the meeting title and the remaining time into the menu bar through `setCountdownOverride`. At zero the controller stops the clip and clears the menu bar text, and the callback posts the starting-now notification for the meeting.

### Settings

The Appearance settings pane shows a "Meeting countdown audio" row once `maraudersMapUnlocked` is true. `maraudersMapPresets` supplies the preset clips in the row, and the button beside the choice opens the file chooser "Choose an audio clip" for an mp3, MPEG-4 audio, wav or aiff file, which `importCustomClip` copies into the support folder. The config keys `maraudersMapAudioClip` and `maraudersMapCustomAudioPath` keep the choice, and the shared settings catalog exposes the row as `marauders_audio`. The "Mischief Managed" button runs `resetMaraudersMap`, which stops the monitoring and restores the default clip.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/marauders-map-detector.swift` | Shared | line 8: MaraudersMapDetector matches the activation phrase in dictation text |
| `native/muesli-native/sources/muesli-native-app/marauders-map-countdown-controller.swift` | Shared | Runs the poll, the clip playback and the one second countdown |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Unlocks the feature, feeds the next meeting and resets it |
| `native/muesli-native/sources/muesli-native-app/sound-controller.swift` | Shared | Holds the preset clips and plays or imports the audio |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the audio row, the preview button and the reset button |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the `marauders_audio` setting for the shared catalog |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores the unlock flag, the clip ID and the custom path in the config |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-app-formatting-tests.swift` | Automated test | Expects `maraudersMapUnlocked` to be set after the spoken phrase |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/marauders-map.md`
- Origin: upstream

Related references:
- [sound-effects.md](sound-effects.md) - Sound effects
- [settings-window.md](settings-window.md) - Settings window and panes
