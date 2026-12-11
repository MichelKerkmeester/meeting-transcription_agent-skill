---
title: "Mute detection for an app"
description: "The app skips meeting detection for calls that come from applications a person marks as muted."
trigger_phrases:
  - "mute detection for an app"
  - "mute meeting detection"
  - "muted meeting detection apps"
  - "don't notify me when a call is detected"
version: 1.0.0.0
---

# Mute detection for an app

## 1. OVERVIEW

The app skips meeting detection for calls that come from applications a person marks as muted.

A person marks apps in the "Meeting Notifications" settings section under "Don't notify me when a call is detected in these apps:". The choices appear while "Auto-detected meetings" is on.

---

## 2. HOW IT WORKS

The app shows a checkbox button for each app in `meetingDetectionAppOptions`. Pressing a button calls `updateMutedMeetingDetectionApp` and sends the change through `setSettingFromUI` with a key that starts with `mute_meeting_detection_`. The setting definition adds or removes the bundle ID in `mutedMeetingDetectionAppBundleIDs` and stores the sorted list.

`MeetingMonitor` reads the list through `mutedDetectionBundleIDsProvider` and places it in `mutedBundleIDs` in the evaluation context. A detected candidate whose `sourceBundleID` is in that set becomes nil before the prompt decision, so the app shows no prompt and reports no activity.

The controller also ignores a muted bundle ID in `recentMeetingActivityCandidate`. That candidate supplies the auto-stop source for a new recording.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2366: mutedMeetingDetectionAppBundleIDs stores the muted bundle IDs in the app config |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Builds the app buttons and sends each change through `setSettingFromUI` |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-options.swift` | Shared | `meetingDetectionAppOptions` lists the app names and bundle IDs |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines a `mute_meeting_detection_` setting for each app with the choices "Muted" and "Not muted" |
| `native/muesli-native/sources/muesli-native-app/meeting-monitor.swift` | Shared | Reads `mutedBundleIDs` and clears a candidate from a muted app |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Supplies the muted set and ignores a muted recent candidate |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-notification-controller-tests.swift` | Automated test | Checks that a muted bundle ID clears the cached meeting candidate |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the default and the config round trip for `mutedMeetingDetectionAppBundleIDs` |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/mute-detection-apps.md`
- Origin: upstream

Related references:
- [detection-notification.md](detection-notification.md) - Shows the prompt for a detected meeting
- [detection-notification-setting.md](detection-notification-setting.md) - Turns detected meeting prompts on or off
