---
title: "Stop recording when a meeting ends"
description: "The app can stop a meeting recording after the call signal from the meeting app disappears."
trigger_phrases:
  - "stop recording when a meeting ends"
  - "meeting auto stop"
  - "meeting_auto_stop_enabled"
  - "stop recording when the call ends"
version: 1.0.0.0
---

# Stop recording when a meeting ends

## 1. OVERVIEW

The app can stop a meeting recording after the call signal from the meeting app disappears.

A person turns this on in the "Recording" section of the Meetings settings under "Stop recording when a meeting ends". The row explains: "Supports Zoom, Teams, Webex and browser meetings. Checks connectivity with Google when the meeting signal disappears. If the check fails, recording may continue for up to 8 minutes."

---

## 2. HOW IT WORKS

With the toggle on, `setMeetingAutoStopEnabled` stores `meetingAutoStopEnabled` and calls `syncMeetingAssertionAutoStop`. That function creates a `MeetingAutoStopObserver` for the active recording when the recording has a `MeetingAutoStopSource` with an `assertionTarget`. The target is Zoom, Teams, Webex or a supported browser, based on the source bundle ID.

`MeetingAutoStopFacts` decides when the end is real. The app must first observe a call assertion and then lose it. While the network is available and the connectivity probe is reachable, the online grace is `onlineGrace` at 15 seconds. When the network or the probe is unavailable, the offline grace is `offlineGrace` at 8 minutes. A loss counts as interrupted when the network was down at the loss or came back in the 60 seconds before it, or when the network or the probe drops during the loss. Such a loss waits for a reachable probe and for `reconnectGrace` at 60 seconds after the last recovery of the network or the probe.

When `meetingAutoStopGracePeriod` expires and the observer has not seen a call assertion, the controller can show the "Meeting signal lost" prompt with the text "Recording continues. Stop if the meeting ended." The action is "Stop Transcribing". The prompt closes after `notificationDuration` at 30 seconds and a dismissal suppresses it for the rest of the recording.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-auto-stop-policy.swift` | Shared | line 292: MeetingAutoStopPolicy matches a candidate to the recorded source |
| `native/muesli-native/sources/muesli-native-app/meeting-assertion-auto-stop.swift` | Shared | `MeetingAutoStopObserver` polls the call assertion and `MeetingAutoStopFacts` applies the grace periods |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `setMeetingAutoStopEnabled` and `syncMeetingAssertionAutoStop` wire the toggle to the recording |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines the `meeting_auto_stop` toggle |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the toggle in the "Recording" section |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-auto-stop-policy-tests.swift` | Automated test | Exercises the observer, assertion patterns, room matching and policy decisions |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/auto-stop-meeting.md`
- Origin: upstream

Related references:
- [auto-record-detected.md](auto-record-detected.md) - Starts recording for a detected meeting without the prompt
- [meeting-detection-signals.md](meeting-detection-signals.md) - Detects the meeting activity that arms the stop check
