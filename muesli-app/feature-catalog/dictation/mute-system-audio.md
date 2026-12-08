---
title: "Mute system audio while dictating"
description: "Mute system audio while dictating quiets the default output device for the length of a dictation and puts the previous values back afterwards."
trigger_phrases:
  - "mute system audio while dictating"
  - "mute system audio during dictation"
  - "audio ducking"
  - "silence other audio"
version: 1.0.0.0
---

# Mute system audio while dictating

## 1. OVERVIEW

Mute system audio while dictating quiets the default output device for the length of a dictation and puts the previous values back afterwards.

The user meets it in Settings, and it acts on the default output device while muesli records.

---

## 2. HOW IT WORKS

Settings lists "Mute system audio during dictation", which writes `muteSystemAudioDuringDictation`. `beginDictationDucking` on `AudioDuckingController` returns when that value is off. Otherwise it marks the session ducked and checks `shouldDuckCurrentOutput`: a `headphoneLike` route is skipped, `inactive` output is skipped, and `active` or `unknown` output is ducked.

`duckCurrentDefaultDevice` sets muted on each output element that it reads as unmuted and keeps the previous value in a `DeviceSnapshot`. When no element could be muted, it sets the volumes to zero instead and keeps those values. `ensureCurrentDefaultDucked` repeats the work when the default device changes during the session.

`restoreDictationDucking` writes the stored values back. It restores at once when the default device reports its earlier sample rate. While the device reports a changed rate it polls every `stabilizationPollInterval` of 0.05 seconds, for at most the default `stabilizationTimeout` of 0.5 seconds. A value is restored only when the element is still muted, or still at zero, so a change the user made during the dictation stays.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/audio-ducking-controller.swift` | Shared | line 53: AudioDuckingController mutes the default output device, keeps the previous values and restores them |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | The `mute_audio` toggle writes `muteSystemAudioDuringDictation` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/audio-ducking-controller-tests.swift` | Automated test | Drives `beginDictationDucking` and `restoreDictationDucking` with a fake device client for the disabled, inactive, headphone and active cases |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/mute-system-audio.md`
- Origin: upstream

Related references:
- [pause-media-during-dictation.md](pause-media-during-dictation.md) - Pause media during dictation
- [microphone-selection.md](microphone-selection.md) - Microphone selection
