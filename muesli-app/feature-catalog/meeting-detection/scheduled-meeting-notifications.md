---
title: "Scheduled meeting reminders"
description: "Scheduled meeting reminders show a panel for a calendar meeting with a join link at its start time or a chosen lead time before it."
trigger_phrases:
  - "scheduled meeting reminders"
  - "scheduled meeting notifications"
  - "meeting reminder timing"
  - "calendar meeting reminder"
version: 1.0.0.0
---

# Scheduled meeting reminders

## 1. OVERVIEW

Scheduled meeting reminders show a panel for a calendar meeting with a join link at its start time or a chosen lead time before it.

A person sets it in Settings, on the "Meetings" pane under "Meeting Notifications", with the "Scheduled meetings" switch and the "Reminder timing" menu. The reminder itself appears as a panel over other windows.

---

## 2. HOW IT WORKS

`ScheduledMeetingNotificationLeadTime` holds the choices `atStart`, `oneMinute`, `threeMinutes` and `fiveMinutes`, and `seconds` turns each choice into a `TimeInterval`. The menu labels read "At start" or a count of minutes followed by "minutes before", and the saved default is `atStart`. `upcomingCandidates` in `ScheduledMeetingNotificationPolicy` keeps the events that `isJoinableMeeting` accepts: an event with a `meetingURL` that is not all-day and not hidden. With the zero lead time the event must already have started within `startPromptGracePeriod`. With a lead time above zero the event must start inside that lead time.

`checkUpcomingCalendarNotifications` on `MuesliController` runs from the calendar refresh and marks each event once. `handleUpcomingMeeting` opens the panel with the title "Upcoming meeting" for an event that starts later, and with "Meeting starting now" for one that starts now or has already started. The subtitle carries the event title and a label for the time until the start. When the lead time is above zero and the start is not imminent, the app also sets a timer for the start and then shows a second panel titled "Meeting starting now". The panel closes on its own after `dismissDuration` unless the pointer rests on it.

The primary button runs the action that `resolved` picks on `MeetingJoinDefaultAction`, and the split button keeps "Join & Transcribe", "Join Only" and "Transcribe Only" reachable. Dismissing the panel suppresses the meeting monitor for the rest of the event.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/scheduled-meeting-notification-lead-time.swift` | Shared | line 6: ScheduledMeetingNotificationLeadTime declares the lead time choices and their seconds |
| `native/muesli-native/sources/muesli-native-app/scheduled-meeting-notification-policy.swift` | Shared | line 28: upcomingCandidates selects the events that earn a reminder |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 4880: checkUpcomingCalendarNotifications shows the reminder from the calendar refresh |
| `native/muesli-native/sources/muesli-native-app/meeting-notification-controller.swift` | Handler | Builds the panel, its countdown and its split action button |
| `native/muesli-native/sources/muesli-native-app/meeting-join-default-action.swift` | Shared | Supplies the action labels that the primary button and the dropdown show |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2328: scheduledMeetingNotificationLeadTime stores the chosen lead time |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `meeting_reminders` toggle and the `meeting_reminder_time` menu |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Meeting Notifications" section with the "Scheduled meetings" and "Reminder timing" rows |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-notification-controller-tests.swift` | Automated test | Checks the candidate lists for the start-time policy and for a lead time |
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the default lead time and its round trip through the config file |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/scheduled-meeting-notifications.md`
- Origin: upstream

Related references:
- [calendar-auto-record.md](calendar-auto-record.md) - Starts the recording from the same calendar check
- [upcoming-meetings-window.md](upcoming-meetings-window.md) - Sets how far ahead calendar events are read
