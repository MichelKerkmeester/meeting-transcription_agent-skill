---
title: "Calendar access"
description: "The app asks for full macOS Calendar access and shows whether that access is allowed."
trigger_phrases:
  - "calendar access"
  - "allow calendar access"
  - "calendar permission"
  - "full calendar access"
version: 1.0.0.0
---

# Calendar access

## 1. OVERVIEW

The app asks for full macOS Calendar access and shows whether that access is allowed.

A person meets it in the onboarding step titled "Bring your meetings into muesli". Settings repeats the same status in its "Calendar access" row.

---

## 2. HOW IT WORKS

`CalendarAccessControl` reads `CalendarPermissionState`. When `granted` is true it shows "Calendar access allowed". Otherwise it shows "Allow Calendar Access" when `canRequest` is true or "Open Calendar Privacy Settings…" when it is false. While a request runs, the button reads "Requesting access…" and stays disabled.

Pressing the button calls `requestAccess`, which calls `requestFullAccessToEvents`. A grant runs the `onGranted` closure. Onboarding passes `calendarAccessDidChange` on the controller, which syncs the monitor and refreshes the calendar list and upcoming events. An error appears below the button. When the app cannot request access, the control shows "Allow muesli full Calendar access in Privacy & Security to show your meetings."

The control refreshes its status when it appears and when the app becomes active. The Settings row keeps its own `CalendarPermissionState`, shows "Granted" when access is allowed and offers "Grant" or "Open Settings" otherwise. The status read never prompts.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/calendar-integration-views.swift` | Handler | line 106: CalendarAccessControl displays the access state and starts the request |
| `native/muesli-native/sources/muesli-native-app/onboarding-view.swift` | Handler | Places the control in the calendar step and refreshes access on a grant |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Calendar access" row with "Grant" or "Open Settings" |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `calendarAccessDidChange` reconciles the monitors and calendar data after a grant |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/calendar-permission-state-tests.swift` | Automated test | Covers permission reads, explicit requests, denied states and refresh tracking |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/calendar-access.md`
- Origin: upstream

Related references:
- [calendar-monitor.md](calendar-monitor.md) - Reads events and attendees from the local calendar
- [calendar-include-hide.md](calendar-include-hide.md) - Chooses which calendars supply meetings
