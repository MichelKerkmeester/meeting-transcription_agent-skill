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

The controls sit above the meeting list on the "Meetings" screen.

---

## 2. HOW IT WORKS

`MeetingBrowserFilter` offers "All time", "Last 2 days", "Last week", "Last 2 weeks", "Last month" and "Last 3 months". `availableFilters` always starts with `.all` and adds an option based on how far back the oldest meeting starts. The date menu shows a checkmark next to the active option.

`MeetingBrowserSort` offers "Newest first" and "Oldest first". `MeetingBrowserLogic` parses each start time, keeps the rows at or after the threshold, sorts them and marks the meetings that have follow-ups. An invalid date survives the "All time" filter and sorts to the oldest end.

`RecordOriginPicker` appears when `showsDeviceOriginFilter` is true and offers "All", "This Mac" and "From iPhone". The selection calls `filterMeetings`, which stores the choice in `meetingOriginFilter` and reloads the rows through `recentMeetings`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 7: MeetingBrowserFilter declares the date choices and their labels |
| `native/muesli-native/sources/muesli-native-app/sync-origin-display.swift` | Handler | `RecordOriginPicker` renders the segmented source picker |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `filterMeetings` stores the origin and refreshes the meeting rows |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | `meetingOriginFilter` holds the selected source |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Exercises filter availability, date filtering, sorting and invalid dates |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meeting-filters.md`
- Origin: upstream

Related references:
- [meetings-screen.md](meetings-screen.md) - Lists meetings and opens one
- [meeting-folders.md](meeting-folders.md) - Groups meetings into nested folders
