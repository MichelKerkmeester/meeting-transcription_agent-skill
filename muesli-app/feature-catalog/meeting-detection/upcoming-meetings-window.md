---
title: "Upcoming meetings window"
description: "The upcoming meetings window sets how far ahead the app lists meetings and checks their reminders."
trigger_phrases:
  - "upcoming meetings window"
  - "next 6 hours"
  - "today only"
  - "upcoming_meetings_day_count"
version: 1.0.0.0
---

# Upcoming meetings window

## 1. OVERVIEW

The upcoming meetings window sets how far ahead the app lists meetings and checks their reminders.

A person picks it under "Upcoming meetings" in the "Calendars" section of Settings. The row text reads "How far ahead to show meetings and check reminders."

---

## 2. HOW IT WORKS

The choices are "Next 6 hours", "Next 12 hours", "Today only", "Two days" and "Three days". An hour choice ends the window a number of hours from now. A day choice ends it at the start of the day that many days from today. The default is "Today only".

`updateUpcomingMeetingsWindow` stores `upcomingMeetingsDayCount` and `upcomingMeetingsHourCount`, then refreshes the upcoming events, checks the scheduled meeting notifications and refreshes meeting detection. `upcomingEvents` on `CalendarMonitor` uses `endDate` on `UpcomingMeetingsWindow` to bound its event query. `staleHiddenEventIDs` prunes hidden event IDs only when the selected window reaches `maxDayCount`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/upcoming-meetings-window.swift` | Shared | line 6: UpcomingMeetingsWindow defines the choices, labels and end date |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | `upcomingMeetingsDayCount`, `upcomingMeetingsHourCount` and `upcomingMeetingsWindow` hold the selection |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `updateUpcomingMeetingsWindow` saves the choice and refreshes calendar data |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines the `upcoming_meetings` setting |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Upcoming meetings" row in the "Calendars" section |
| `native/muesli-native/sources/muesli-native-app/calendar-monitor.swift` | Shared | `upcomingEvents` uses the window end date for the event query |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/upcoming-meetings-window-tests.swift` | Automated test | Covers hour and day windows, invalid values and config decoding |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/upcoming-meetings-window.md`
- Origin: upstream

Related references:
- [calendar-include-hide.md](calendar-include-hide.md) - Chooses which calendars supply meetings
- [scheduled-meeting-notifications.md](scheduled-meeting-notifications.md) - Sends reminders for scheduled meetings
