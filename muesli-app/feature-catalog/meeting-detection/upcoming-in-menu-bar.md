---
title: "Upcoming meetings in the menu bar"
description: "The menu bar menu lists the upcoming calendar meetings in groups, with the time of each event and a submenu to record it or hide it."
trigger_phrases:
  - "upcoming meetings in the menu bar"
  - "menu bar meeting list"
  - "next meeting in menu bar"
  - "menu bar calendar events"
version: 1.0.0.0
---

# Upcoming meetings in the menu bar

## 1. OVERVIEW

The menu bar menu lists the upcoming calendar meetings in groups, with the time of each event and a submenu to record it or hide it.

A person opens the muesli menu from the menu bar. The list sits above the menu commands and is absent when no event is coming up.

---

## 2. HOW IT WORKS

### Menu content

`StatusBarController` rebuilds the menu each time it opens, through `menuNeedsUpdate` and `rebuildMenu`. `rebuildMenu` reads `visibleUpcomingCalendarEvents` from `AppState` and passes the events to `addUpcomingEventsSection` when the list is not empty, then adds a separator and the usual commands.

`addUpcomingEventsSection` drops the events that have already started and sorts the rest by start. The events that start within the coming hour share one header that reads "Starts in" followed by the time left. Later events are grouped by day under a "Today", "Tomorrow" or date header, and each day group shows only its first events. A row shows the event title and its start and end time.

Each row carries a submenu. "Record Meeting" starts a recording for the event. "Hide from muesli" hides the occurrence from the Today band of the Meetings list and from reminders without deleting the calendar event.

### Menu bar title

`updateMenuBarTitle` writes the menu bar title. With `showNextMeetingInMenuBar` on, it takes the first visible event that starts before the end of the day, shortens a long title and adds the time left while the start is within the hour.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | line 432: addUpcomingEventsSection groups the events and builds their rows |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 272: visibleUpcomingCalendarEvents filters the cached events for the list |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2420: showNextMeetingInMenuBar stores the menu bar title switch |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `show_next_meeting` toggle labelled "Show next meeting in menu bar" |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Show next meeting in menu bar" row in Settings |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/google-calendar-tests.swift` | Automated test | Checks which events `visibleUpcomingCalendarEvents` keeps for the calendar surfaces |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/upcoming-in-menu-bar.md`
- Origin: upstream

Related references:
- [meeting-links-only.md](meeting-links-only.md) - Hides events without a join link from this list
- [upcoming-meetings-window.md](upcoming-meetings-window.md) - Sets how far ahead the list reads events
