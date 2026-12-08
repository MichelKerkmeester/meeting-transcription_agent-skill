---
title: "Microphone selection"
description: "The microphone setting chooses the input device that dictation records from or lets the app follow the system input."
trigger_phrases:
  - "microphone selection"
  - "dictation microphone"
  - "choose a microphone"
  - "automatic microphone"
version: 1.0.0.0
---

# Microphone selection

## 1. OVERVIEW

The microphone setting chooses the input device that dictation records from or lets the app follow the system input.

Users meet it in the "Transcription" section of the "Dictations" pane in the "Settings" screen.

---

## 2. HOW IT WORKS

The row is labeled "Microphone" and its description says that "Automatic" uses the system input or the Mac microphone with AirPods. The menu lists "Automatic" and each input device by name from `AudioInputDeviceInfo`. A selection calls `selectDictationInputDeviceUID` and is stored in `dictationInputDeviceUID`.

Before a dictation the route controller resolves a preferred input. A chosen device wins. With "Automatic", a headphone output records from the built-in microphone and a speaker output uses the system default. An unknown Bluetooth route without terminal data also uses the built-in microphone. A closed lid reports the built-in microphone as unavailable.

The app lists devices that CoreAudio reports as input streams and skips the system default aggregate. When the chosen device is gone, the setting reports "This microphone is no longer available." and the route uses the automatic policy.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/audio-route-controller.swift` | Shared | line 57: AudioInputDeviceInfo describes an input device and the controller resolves the preferred input for dictation |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `selectDictationInputDeviceUID` stores the choice and `refreshDictationInputDevices` refreshes the device list |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | The "Microphone" row renders the `dictation_microphone` control and refreshes the device list |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the "Dictation microphone" choices, readback and unavailable message |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | `dictationInputDeviceUID` stores the selected device identifier |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-audio-route-controller-tests.swift` | Automated test | Checks the preferred input for headphone routes, a chosen device and a missing device |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/microphone-selection.md`
- Origin: upstream

Related references:
- [dictation-hotkey.md](dictation-hotkey.md) - Starts dictation from the keyboard
- [dictations-history.md](dictations-history.md) - Lists the recorded dictations
