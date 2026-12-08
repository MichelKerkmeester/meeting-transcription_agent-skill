---
title: "Calendar monitoring"
description: "The app reads events and attendees from the calendars that macOS Calendar exposes for meeting detection and upcoming meetings."
trigger_phrases:
  - "calendar monitoring"
  - "calendar monitor"
  - "read calendar events"
  - "calendar attendees"
version: 1.0.0.0
---

# Calendar monitoring

## 1. OVERVIEW

The app reads events and attendees from the calendars that macOS Calendar exposes for meeting detection and upcoming meetings.

A person meets the result in meeting titles, the upcoming meetings list and saved participants after granting Calendar access. The monitor runs when the onboarding choice includes meetings or when a meeting feature needs calendar data.

---

## 2. HOW IT WORKS

`start` on `CalendarMonitor` proceeds only when `canConfirmMissingEvents` is true, which means the app has full Calendar access. Its default `requestAccess` closure calls `requestFullAccessToEvents` and a granted start registers for `.EKEventStoreChanged`. When EventKit reports a change, `onCalendarChanged` lets the controller refresh the calendar list, the upcoming events, the pending attendee data and meeting detection.

`upcomingEvents` on `CalendarMonitor` creates a fresh `EKEventStore`, queries from now to `endDate` on `UpcomingMeetingsWindow`, skips all-day events and builds a `UnifiedCalendarEvent` for each event. Each event carries its calendar, occurrence identity, meeting link from `extractMeetingURL` and attendees. The result drops hidden calendars and sorts by start date.

`CalendarMonitor` resolves the participants for a saved occurrence with `attendees` from a fresh store and skips resource and room participants. `CalendarAttendee` values are deduplicated by email address or calendar identifier. The controller uses the cached event attendees when it can and calls `attendees` otherwise.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/calendar-monitor.swift` | Shared | line 76: CalendarMonitor reads events, attendees and available calendars |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Starts the monitor and refreshes calendar data on a change |
| `native/muesli-native/sources/muesli-native-app/upcoming-meetings-window.swift` | Shared | `endDate` bounds the upcoming event query |
| `native/muesli-native/sources/muesli-native-app/google-calendar-client.swift` | Shared | `UnifiedCalendarEvent` holds the event, occurrence and attendee values |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/calendar-monitor-lifecycle-tests.swift` | Automated test | Covers authorization, repeated starts and stops and stale callbacks |
| `native/muesli-native/tests/muesli-tests/google-calendar-tests.swift` | Automated test | Covers the `findMeetingURL` extraction of meeting links |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/calendar-monitor.md`
- Origin: upstream

Related references:
- [calendar-access.md](calendar-access.md) - Requests and reports Calendar access
- [calendar-include-hide.md](calendar-include-hide.md) - Chooses which calendars supply meetings
