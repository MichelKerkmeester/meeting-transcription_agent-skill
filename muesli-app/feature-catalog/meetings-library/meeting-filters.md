---
title: "Meeting list filters"
description: "The meeting list filters meetings by date range, sort order and the device that made the recording."
trigger_phrases:
  - "meeting list filters"
  - "filter meetings by date"
  - "sort meetings"
  - "meeting source filter"
version: 1.0.0.0
---

# Meeting list filters

## 1. OVERVIEW

The meeting list filters meetings by date range, sort order and the device that made the recording.

The search field and the scope menu sit on top of the "Meetings" list; the date range and the sort order are in its action panel.

---

## 2. HOW IT WORKS

`MeetingBrowserFilter` offers "All time", "Last 2 days", "Last week", "Last 2 weeks", "Last month" and "Last 3 months". `availableFilters` always starts with `.all` and adds an option based on how far back the oldest meeting starts. "Date range" in the action panel (Command-K) lists them, with a checkmark next to the active option.

`MeetingBrowserSort` offers "Newest first" and "Oldest first" under "Sort order" in the action panel. `MeetingBrowserLogic` parses each start time, keeps the rows at or after the threshold, sorts them and marks the meetings that have follow-ups. An invalid date survives the "All time" filter and sorts to the oldest end.

The scope menu lists the sources when `showsDeviceOriginFilter` is true: "All sources", "This Mac" and "From iPhone". The selection calls `filterMeetings`, which stores the choice in `meetingOriginFilter` and reloads the rows through `recentMeetings`.

The search field, "Search meetings…", narrows the rows through `titleQuery`, matching titles without regard to case or accents, and it works beside the date range and the source. The action bar names an active date range, sort order or source after the meeting count. When the three of them hide every meeting, the empty state offers "Clear filters", which `MeetingBrowserLogic.emptyStateActions` asks for as soon as one filter is on, and that button puts the date range back on "All time", the source on "All" and the title field on empty.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 7: MeetingBrowserFilter declares the date choices and their labels |
| `native/muesli-native/sources/muesli-native-app/sync-origin-display.swift` | Handler | `RecordOriginFilter.label` names each source in the scope menu |
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 945: screenActions offers the sort order and the date range in the action panel |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `filterMeetings` stores the origin and refreshes the meeting rows |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | `meetingOriginFilter` holds the selected source |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Exercises filter availability, date filtering, sorting, invalid dates, the title filter and the empty state actions |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-filters.md`
- Origin: fork-changed (meetings-list-review)

Related references:
- [meetings-screen.md](meetings-screen.md) - Lists meetings and opens one
- [meeting-folders.md](meeting-folders.md) - Groups meetings into nested folders
