---
title: "Include or hide calendars"
description: "A person chooses which calendars supply meetings and hides the other calendars from the meeting lists."
trigger_phrases:
  - "include or hide calendars"
  - "disabled calendars"
  - "choose calendars"
  - "calendar include hide"
version: 1.0.0.0
---

# Include or hide calendars

## 1. OVERVIEW

A person chooses which calendars supply meetings and hides the other calendars from the meeting lists.

The choices sit in the "Calendars" section of Settings after calendar access is granted. The app stores hidden calendar identifiers in `disabledCalendarIDs`.

---

## 2. HOW IT WORKS

`calendarSourcesControl` groups the calendars by account source. Each calendar has a checkbox button with the accessibility value "Included" or "Hidden". Pressing a button calls `updateDisabledCalendar` and sends the change through `setSettingFromUI`. The per-calendar setting adds or removes the ID in `disabledCalendarIDs` and refreshes the upcoming calendar events.

The filter drops an event when its `calendarID` is in the set. An event with no calendar ID passes through. `upcomingEvents` on `CalendarMonitor` applies the filter to EventKit events.

When every calendar is hidden, the upcoming list can be empty. The settings list still shows each calendar so a person can turn it back on.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2448: disabledCalendarIDs stores hidden calendar IDs in the app config |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | `calendarSourcesControl` draws the calendar buttons and sends each change |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines a per-calendar setting with "Included" and "Hidden" choices |
| `native/muesli-native/sources/muesli-native-app/calendar-monitor.swift` | Shared | `upcomingEvents` filters events from hidden calendars |
| `native/muesli-native/sources/muesli-native-app/google-calendar-client.swift` | Shared | `filter` on `UnifiedCalendarEvent` drops hidden events |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `refreshUpcomingCalendarEvents` passes the hidden IDs to the calendar query |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/disabled-calendar-filter-tests.swift` | Automated test | Checks the per-calendar filter for empty, matching, unknown and missing calendar IDs |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/calendar-include-hide.md`
- Origin: upstream

Related references:
- [calendar-monitor.md](calendar-monitor.md) - Reads events and attendees from the local calendar
- [upcoming-meetings-window.md](upcoming-meetings-window.md) - Sets how far ahead meetings are listed
