---
title: "Auto-record detected meetings"
description: "A detected meeting starts recording at once when its platform is listed in the auto-record configuration."
trigger_phrases:
  - "auto-record detected meetings"
  - "auto record detected meeting"
  - "auto_record_detected_meeting_platforms"
  - "start recording without the detection prompt"
version: 1.0.0.0
---

# Auto-record detected meetings

## 1. OVERVIEW

A detected meeting starts recording at once when its platform is listed in the auto-record configuration.

In this fork, a platform in the list starts a recording without a click on the detection prompt. The list is stored in the config field `autoRecordDetectedMeetingPlatforms` under the key `auto_record_detected_meeting_platforms`.

---

## 2. HOW IT WORKS

The meeting monitor sends a detected candidate to `onPromptCandidateChanged`. The controller calls `autoRecordDetectedMeetingIfEnabled` before it calls `presentMeetingDetection`. The automatic start happens only when the platform raw value is in `autoRecordDetectedMeetingPlatforms`, the same detected session has not had an automatic attempt, no calendar notification is visible, no recording is active and no recording is starting.

The function records the attempt in `autoRecordAttemptedSuppressionID` and calls `startRecordingFromDetectedMeeting`. That function takes the title from a matching calendar event. When no event matches, it uses the app name for an unknown platform and the platform display name otherwise. It starts the recording through `startMeetingRecordingFromEntryPoint` with the detected candidate as the auto-stop source and `startOrigin` set to `.detectedPrompt`, then tells the meeting monitor that recording started.

If the start fails, the controller refreshes the meeting monitor and falls through to `presentMeetingDetection` and the prompt path. Each detected session gets one automatic attempt. A non-empty list also counts as a reason to run the meeting monitor. An empty list leaves the prompt path in place for every platform.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 11493: autoRecordDetectedMeetingIfEnabled decides and starts the automatic recording |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | `autoRecordDetectedMeetingPlatforms` stores the platform list under `auto_record_detected_meeting_platforms` |
| `native/muesli-native/sources/muesli-native-app/meeting-candidate-resolver.swift` | Shared | `MeetingCandidate` holds the platform, app name and `suppressionID` used by the guard |
| `native/muesli-native/sources/muesli-native-app/meeting-auto-stop-policy.swift` | Shared | `MeetingAutoStopSource` carries the detected candidate into the recording |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the default and the config round trip for `autoRecordDetectedMeetingPlatforms` |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/auto-record-detected.md`
- Origin: fork-added (auto-record-detected-meetings)

Related references:
- [detection-notification.md](detection-notification.md) - Shows the prompt when a meeting is detected
- [auto-stop-meeting.md](auto-stop-meeting.md) - Stops the recording when the call signal disappears
