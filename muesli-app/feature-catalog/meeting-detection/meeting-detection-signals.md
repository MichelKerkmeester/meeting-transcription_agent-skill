---
title: "Meeting detection"
description: "muesli combines microphone, camera, app, browser and audio signals to decide that a meeting is taking place."
trigger_phrases:
  - "meeting detection"
  - "meeting detector"
  - "detect meetings automatically"
  - "meeting signals"
version: 1.0.0.0
---

# Meeting detection

## 1. OVERVIEW

muesli combines microphone, camera, app, browser and audio signals to decide that a meeting is taking place.

Anyone who joins a call in a meeting app or in a browser tab meets it as the "Meeting detected" card.

---

## 2. HOW IT WORKS

`MeetingMonitor` starts `CameraActivityMonitor`, `MicrophoneActivityMonitor`, `RunningApplicationStore` and the sensor attribution monitor. Each of them reports a change. The monitor then runs one evaluation pass. A fallback loop runs a pass again after an interval, so a quiet system still re-checks. `installFallbackEvaluationLoop` replaces the loop only when the interval changes.

One pass builds a `MeetingSignalSnapshot` from the microphone flag, the camera flag, the calendar event, the frontmost app, the browser meetings and the audio input processes. `MeetingCandidateResolver` turns the snapshot into at most one `MeetingCandidate` with an id, a platform and the evidence behind it. `MeetingPromptStateMachine` allows the card only after the same candidate has held for `candidateStabilityDelay`. `presentMeetingDetection` in the app controller then shows it. In this fork `autoRecordDetectedMeetingIfEnabled` runs first, and the card shows only when it returns false.

`MeetingDetector` is the pure evaluator: `MeetingSignals` in, `MeetingDetection` out, with no system calls. It ranks camera with microphone first, then a calendar event with microphone, then the app that was frontmost during the activity, then a strong meeting app, then a frontmost browser, then a weak app such as WhatsApp, while Slack is skipped at that tier because it needs attributed audio. `detectedKeys` keeps one detection per app or calendar event. After `idleResetThreshold` consecutive idle passes the detector clears that memory. `suppress` closes the detector for a time and `suppressWhileActive` closes it with no end date. No other implementation file names `MeetingDetector`, so the running app works from `MeetingCandidateResolver`. When `detectionEnabledProvider` reports false, a pass only dismisses a visible card. In this fork the provider also reports true while a platform is listed in `autoRecordDetectedMeetingPlatforms`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-detector.swift` | Shared | line 67: MeetingDetector scores the signals and returns one detection |
| `native/muesli-native/sources/muesli-native-app/meeting-monitor.swift` | Shared | line 12: MeetingMonitor owns the sensors and runs the evaluation passes |
| `native/muesli-native/sources/muesli-native-app/meeting-candidate-resolver.swift` | Shared | line 276: MeetingCandidateResolver turns a signal snapshot into one candidate |
| `native/muesli-native/sources/muesli-native-app/meeting-prompt-state-machine.swift` | Shared | line 41: MeetingPromptStateMachine decides when the card may appear |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 11418: presentMeetingDetection shows the detection for a candidate |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-detector-tests.swift` | Automated test | Drives the detector through each signal priority |
| `native/muesli-native/tests/muesli-tests/meeting-candidate-resolver-tests.swift` | Automated test | Drives candidate resolution from a signal snapshot |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/meeting-detection-signals.md`
- Origin: fork-changed (auto-record-detected-meetings)

Related references:
- [browser-meeting-activity.md](browser-meeting-activity.md) - Reads a meeting URL from a browser tab
- [detection-notification.md](detection-notification.md) - Shows the card for a detected meeting
