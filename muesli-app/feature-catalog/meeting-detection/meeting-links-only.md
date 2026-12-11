---
title: "Meetings with a link only"
description: "The meeting link filter hides calendar events that have no join link from the calendar surfaces while the cached event list keeps them."
trigger_phrases:
  - "meetings with a link only"
  - "only show events with a meeting link"
  - "hide events without a meeting link"
  - "calendar meeting link filter"
version: 1.0.0.0
---

# Meetings with a link only

## 1. OVERVIEW

The meeting link filter hides calendar events that have no join link from the calendar surfaces while the cached event list keeps them.

A person sets it in Settings, on the "Meetings" pane under "Calendars", with the "Only show events with a meeting link" switch. The switch starts on.

---

## 2. HOW IT WORKS

`updateCalendarMeetingLinkFilter` writes `calendarMeetingLinksOnly` through `updateConfig`, then refreshes the status bar menu and the meeting monitor with the `calendarChanged` trigger. `visibleUpcomingCalendarEvents` on `AppState` reads the cached `upcomingCalendarEvents` and drops the all-day events and the events in `hiddenCalendarEventIDs`. While the setting is on it also drops the events that carry no `meetingURL`. The cached list itself is not changed.

The menu bar section built by `addUpcomingEventsSection` and the Today band of the Meetings list both work from the filtered list. Scheduled prompts and auto-record read the unfiltered cache and call `isJoinableMeeting`, which needs a link, so turning the filter off does not widen them.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 3558: updateCalendarMeetingLinkFilter saves the switch and refreshes the calendar surfaces |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 272: visibleUpcomingCalendarEvents applies the link filter to the cached events |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2427: calendarMeetingLinksOnly stores the switch |
| `native/muesli-native/sources/muesli-native-app/scheduled-meeting-notification-policy.swift` | Shared | line 133: isJoinableMeeting keeps the link requirement for prompts and auto-record |
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | line 432: addUpcomingEventsSection builds the menu bar section from the filtered list |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `calendar_meeting_links_only` toggle labelled "Only show events with a meeting link" |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Only show events with a meeting link" row in the "Calendars" section |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/google-calendar-tests.swift` | Automated test | Checks the filtered list, the kept cache and the unchanged prompt candidates |
| `native/muesli-native/tests/muesli-tests/computer-use-settings-tests.swift` | Automated test | Checks that the setting persists both choices through the shared settings executor |

---

## 4. SOURCE METADATA

- Group: Meeting detection
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-detection/meeting-links-only.md`
- Origin: upstream

Related references:
- [upcoming-in-menu-bar.md](upcoming-in-menu-bar.md) - Lists the filtered events in the menu bar
- [upcoming-meetings-window.md](upcoming-meetings-window.md) - Sets how far ahead the cached event list reaches
