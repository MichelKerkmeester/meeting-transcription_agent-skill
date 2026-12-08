---
title: "Microphone recovery"
description: "When the microphone track stops delivering samples during a meeting, muesli opens a recovery episode and asks the microphone recorder for a new capture attempt."
trigger_phrases:
  - "microphone recovery"
  - "microphone audio missing"
  - "microphone capture degraded"
  - "no microphone samples"
version: 1.0.0.0
---

# Microphone recovery

## 1. OVERVIEW

When the microphone track stops delivering samples during a meeting, muesli opens a recovery episode and asks the microphone recorder for a new capture attempt.

The person does not start it. A warning banner in the meeting detail view names the missing or silent microphone audio.

---

## 2. HOW IT WORKS

### Core behavior

`MeetingMicRecoveryCoordinator` reads each snapshot from the microphone health tracker. A state of `micCallbacksMissing` or `micAllZeroWhileSystemActive` opens one episode, and flaps inside a degraded period stay in the same episode.

The episode reserves an attempt when `attemptCooldown` allows it, up to `maxAttemptsPerEpisode`. Each attempt calls the `recoveryRequest` hook, which the meeting session wires to `requestHealthRecovery` on the microphone recorder. That call starts a handoff to the other capture backend when the system default route is in use. It reports unavailable or busy without a handoff when the recorder is neither running nor failed, or another handoff is under way. During a meeting the episode closes as recovered after `sustainedHealthySeconds` of healthy delivery. When the meeting ends first, `finishMeeting` closes it as recovered if healthy delivery has started and as unrecovered otherwise.

While a route transition is settling, the dispatch waits and retries. When the input is muted at the source before an episode opens, muesli treats the silence as user intent and skips recovery.

### What the user sees

The meeting detail view shows a banner while the meeting records and the microphone state carries a message. The text comes from `userMessage` on `MeetingMicHealthState`, for example "Microphone audio is silent. This meeting transcript may miss your side." When the meeting ends with the episode still degraded, muesli records the `meetingMicrophoneCaptureFailed` diagnostic incident.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-mic-recovery-coordinator.swift` | Shared | line 27: MeetingMicRecoveryTrigger carries the reason and the sample requirement |
| `native/muesli-native/sources/muesli-native-app/meeting-session.swift` | Shared | Wires the coordinator to the recorder and the health tracker |
| `native/muesli-native/sources/muesli-native-app/meeting-mic-recording.swift` | Shared | requestHealthRecovery starts the handoff to another backend |
| `native/muesli-native/sources/muesli-native-app/meeting-mic-health-tracker.swift` | Shared | Classifies the microphone state and the user message |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | The warning banner shows the microphone message |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Routes the health snapshot to the active meeting warning |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-mic-recovery-coordinator-tests.swift` | Automated test | Checks the recovery episodes, the attempt cap and the cooldown |
| `native/muesli-native/tests/muesli-tests/meeting-mic-health-tracker-tests.swift` | Automated test | Checks the microphone health states and the warning messages |

---

## 4. SOURCE METADATA

- Group: Meeting recording
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-recording/microphone-recovery.md`
- Origin: upstream

Related references:
- [meeting-microphone.md](meeting-microphone.md) - Meeting microphone capture
- [system-diarization-failure.md](system-diarization-failure.md) - Speaker labeling failure signal
