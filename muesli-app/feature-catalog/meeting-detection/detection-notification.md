---
title: "Detected meeting prompt"
description: "A small card names the detected meeting and offers to start transcribing it."
trigger_phrases:
  - "detected meeting prompt"
  - "meeting detected card"
  - "start transcribing from a detection"
  - "detected meeting notification"
version: 1.0.0.0
---

# Detected meeting prompt

## 1. OVERVIEW

A small card names the detected meeting and offers to start transcribing it.

A person in a call meets it as a panel in the top right corner of the screen, with a countdown before it goes away. In this fork a call on a platform listed in `autoRecordDetectedMeetingPlatforms` starts recording without the card. Each detected call gets one automatic attempt, and the card stays the fallback.

---

## 2. HOW IT WORKS

When the prompt state machine returns a show decision, `presentMeetingDetection` checks `showMeetingDetectionNotification`, then checks that no calendar prompt and no recording is in the way. It calls `show` on `MeetingNotificationController` with the title "Meeting detected" and the calendar title, the platform name or the app name as subtitle.

The card is a borderless `NSPanel` that does not take focus and sits at screen saver level. A bar along the bottom counts down `dismissDuration`. Hovering over the card pauses the countdown and leaving resumes it. When the countdown ends the panel fades out and calls `onAutoDismiss`, which marks the candidate as auto-dismissed. The call is skipped when a hover paused the countdown during the fade.

The detected meeting card carries no join link, so it shows one button labelled "Start Transcribing". A prompt that passes a `meetingURL` with a join handler instead uses a split button: `MeetingJoinDefaultAction` picks the armed action from "Join & Transcribe", "Join Only" and "Transcribe Only". A chevron opens the other actions. Closing the card calls `onClose`. The app controller then marks the prompt closed.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-notification-controller.swift` | Handler | line 11: MeetingNotificationController builds and dismisses the panel |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 11518: presentMeetingDetection supplies the text and the callbacks |
| `native/muesli-native/sources/muesli-native-app/meeting-prompt-state-machine.swift` | Shared | line 41: MeetingPromptStateMachine decides when a card may appear |
| `native/muesli-native/sources/muesli-native-app/meeting-join-default-action.swift` | Shared | line 9: MeetingJoinDefaultAction holds the button labels |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-notification-controller-tests.swift` | Automated test | Covers the auto-dismiss and close callback guards and the button labels |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/detection-notification.md`
- Origin: fork-changed (auto-record-detected-meetings)

Related references:
- [detection-notification-setting.md](detection-notification-setting.md) - Turns the detected meeting card on or off
- [meeting-detection-signals.md](meeting-detection-signals.md) - Combines the signals into one meeting
