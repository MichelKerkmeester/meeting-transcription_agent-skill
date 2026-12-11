---
title: "Sound effects"
description: "The app plays cue sounds for dictation, Quill and model preparation events."
trigger_phrases:
  - "sound effects"
  - "dictation sounds"
  - "quill sounds"
  - "model ready sound"
version: 1.0.0.0
---

# Sound effects

## 1. OVERVIEW

The app plays cue sounds for dictation, Quill and model preparation events.

The user meets the cues during dictation, Quill and onboarding. The "Play sound effects" toggle sits in the Appearance section of Settings and the "Play Quill sounds" toggle sits in the Quill section of the Experimental pane.

---

## 2. HOW IT WORKS

`SoundController` plays the system sounds `Tink` for dictation start, `Purr` for the dictation release cue and `Glass` when a model becomes ready. It plays the bundled clips `quill-activate` and `quill-release` for Quill. The app calls `prewarmLifecycleSounds` at launch.

`soundEnabled` defaults to true and controls the "Play sound effects" toggle. `quilSoundEnabled` controls the "Play Quill sounds" toggle separately. The controller skips dictation and Quill cues when the default output is headphone-like. Dictation cues also wait until no meeting is recording.

The model-ready cue plays through `playModelReady` when an onboarding model finishes preparing. The call passes `soundEnabled` as the gate.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/sound-controller.swift` | Handler | line 10: SoundController plays lifecycle cues and prewarms their sounds |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 13391: shouldPlayDictationLifecycleSounds gates dictation cues on meeting state and output device |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | line 171: settingsDefinitions registers the sound toggles |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2414: soundEnabled declares the sound setting and its default |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the sound toggles in the Appearance and Quill settings sections |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/appearance-effects-tests.swift` | Automated test | Covers disabled cues and the bundled Quill sound assets |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/sound-effects.md`
- Origin: upstream

Related references:
- [marauders-map.md](marauders-map.md) - Uses the same sound controller for the countdown clip
- [settings-window.md](settings-window.md) - Holds the sound toggles
