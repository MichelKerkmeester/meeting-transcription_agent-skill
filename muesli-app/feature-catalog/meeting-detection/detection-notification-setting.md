---
title: "Detected meeting notifications"
description: "A Settings switch turns the detected meeting card on or off."
trigger_phrases:
  - "detected meeting notifications"
  - "auto-detected meetings"
  - "turn off meeting detection"
  - "meeting detection switch"
version: 1.0.0.0
---

# Detected meeting notifications

## 1. OVERVIEW

A Settings switch turns the detected meeting card on or off.

A person meets it in the "Settings" window under the "Meeting Notifications" section, in a row named "Auto-detected meetings".

---

## 2. HOW IT WORKS

`showMeetingDetectionNotification` in `AppConfig` is a boolean that defaults to true. The value is stored in the config JSON under `show_meeting_detection_notification`. Decoding falls back to the default when the key is missing. A missing key also leaves `showScheduledMeetingNotifications` on the same value.

The control in that row is `settingsControl("meeting_detection")`. The definition in the settings catalog is `toggle("meeting_detection", "Detected meeting notifications", \.showMeetingDetectionNotification)`. The row carries the text "Detects calls from browser, camera, microphone, or app audio activity.".

`detectionEnabledProvider` reads the switch on every detection pass. When it reports false, a visible card is dismissed and no new card appears. `syncMeetingDetectionMonitor` stops the monitor once no meeting setting needs it and dismisses a presented detection. In this fork a platform listed in `autoRecordDetectedMeetingPlatforms` counts as such a setting, so the monitor keeps running while the switch is off. While the switch is off, the muted app list under it is hidden, so `mutedMeetingDetectionAppBundleIDs` cannot be edited there.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2330: showMeetingDetectionNotification holds the saved value |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | line 665: toggle declares the setting id and its label |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 3470: settingsCompactRow draws the row and hosts the control |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 4848: syncMeetingDetectionMonitor stops the monitor when nothing needs it |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the default value and the saved value of the switch |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/detection-notification-setting.md`
- Origin: fork-changed (auto-record-detected-meetings)

Related references:
- [detection-notification.md](detection-notification.md) - Shows the card for a detected meeting
- [meeting-detection-signals.md](meeting-detection-signals.md) - Combines the signals into one meeting
