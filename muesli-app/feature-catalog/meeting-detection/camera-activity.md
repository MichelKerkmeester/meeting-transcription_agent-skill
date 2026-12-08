---
title: "Camera activity detection"
description: "muesli listens to the system camera devices and reports when any of them is running."
trigger_phrases:
  - "camera activity detection"
  - "camera in use"
  - "camera as a meeting signal"
  - "detect a video call from the camera"
version: 1.0.0.0
---

# Camera activity detection

## 1. OVERVIEW

muesli listens to the system camera devices and reports when any of them is running.

A person in a video call meets it as one of the signals that leads to a detected meeting.

---

## 2. HOW IT WORKS

`CameraActivityMonitor` is a main actor facade over `CoreMediaIOCameraActivityObserver`. `start()`, `stop()` and `refresh()` hand their work to a serial queue, so a stalled media driver does not hold the main thread. A generation counter drops callbacks that arrive after a stop. `onCameraStateChanged` fires only when the flag really changes.

The observer enumerates camera input streams through `kCMIOHardwarePropertyDevices` and adds a listener for `kCMIODevicePropertyDeviceIsRunningSomewhere` on every device. A second listener on the system object picks up cameras that are plugged in or removed. `isCameraActive` is true when any monitored device reports that it is running.

The flag is one input, not a detection of its own. `MeetingMediaSignalFilter` drops the camera while muesli is the app that owns it. `bestForegroundCameraApp` in the resolver returns nil unless the microphone is running too. `currentDetection` in `MeetingDetector` follows the same rule.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/camera-activity-monitor.swift` | Shared | line 13: CameraActivityMonitor runs its observer on a serial queue and publishes the camera state on the main actor |
| `native/muesli-native/sources/muesli-native-app/meeting-monitor.swift` | Shared | line 247: MeetingMediaSignalFilter removes the camera signal that muesli owns |
| `native/muesli-native/sources/muesli-native-app/meeting-candidate-resolver.swift` | Shared | line 276: MeetingCandidateResolver needs the microphone for a camera app |
| `native/muesli-native/sources/muesli-native-app/meeting-detector.swift` | Shared | line 67: MeetingDetector ranks camera with microphone first |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/camera-activity-monitor-tests.swift` | Automated test | Checks that camera work stays off the main actor and stops cleanly |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/camera-activity.md`
- Origin: upstream

Related references:
- [microphone-activity.md](microphone-activity.md) - Reports when the microphone is running
- [meeting-detection-signals.md](meeting-detection-signals.md) - Combines the signals into one meeting
