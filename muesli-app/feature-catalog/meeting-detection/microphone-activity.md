---
title: "Microphone activity detection"
description: "muesli watches the default input device and reports when the microphone is running."
trigger_phrases:
  - "microphone activity detection"
  - "microphone in use"
  - "microphone as a meeting signal"
version: 1.0.0.0
---

# Microphone activity detection

## 1. OVERVIEW

muesli watches the default input device and reports when the microphone is running.

A person who speaks on a call meets it as one of the signals behind a detected meeting.

---

## 2. HOW IT WORKS

`MicrophoneActivityMonitor` holds one `MicrophoneActivitySnapshot` with `deviceID`, `isActive` and `isMuted`. It calls `onActivityChanged` after each update. `start()` and `stop()` hand the work to a serial queue. A generation counter drops a snapshot that arrives after a stop.

`CoreAudioMicrophoneActivityObserver` reads the device from `kAudioHardwarePropertyDefaultInputDevice`, adds a listener for `kAudioDevicePropertyDeviceIsRunningSomewhere` and reinstalls the listener when the default device changes. A failed registration of that listener is written to stderr and leaves `isActive` empty rather than false. `isMuted` is filled only when the observer is created with `observesMute`. `MicrophoneActivityMonitor` creates its observer without that flag.

The flag is one input, not a detection of its own. `MeetingMediaSignalFilter` drops the microphone while muesli is the app that owns it. `MeetingDetector` then needs a second signal, such as a calendar event, a frontmost app or a known meeting app, before it reports a meeting.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/microphone-activity-observer.swift` | Shared | line 17: MicrophoneActivityMonitor publishes the input device state |
| `native/muesli-native/sources/muesli-native-app/meeting-monitor.swift` | Shared | line 247: MeetingMediaSignalFilter removes the microphone signal that muesli owns |
| `native/muesli-native/sources/muesli-native-app/meeting-detector.swift` | Shared | line 67: MeetingDetector pairs the microphone with a second signal |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/microphone-activity-monitor-tests.swift` | Automated test | Checks that listener work stays off the main actor and stops cleanly |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/microphone-activity.md`
- Origin: upstream

Related references:
- [camera-activity.md](camera-activity.md) - Reports when a camera is running
- [meeting-detection-signals.md](meeting-detection-signals.md) - Combines the signals into one meeting
