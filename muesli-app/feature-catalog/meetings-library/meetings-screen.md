---
title: "Meetings screen"
description: "The Meetings screen is a keyboard list of meetings with a search field on top, the Today band, one-line rows, a detail pane and an action bar."
trigger_phrases:
  - "meetings screen"
  - "meetings list"
  - "open a meeting"
  - "meetings search field"
  - "meeting detail pane"
version: 1.0.0.0
---

# Meetings screen

## 1. OVERVIEW

The Meetings screen is a keyboard list of meetings: a search field on top, the Today band, one line per meeting and an action bar along the bottom edge.

The user opens it from the "Meetings" item in the sidebar. The page has no title: the search field is the top of the page.

---

## 2. HOW IT WORKS

The search field reads "Search meetings…" and narrows the rows to the meetings whose title holds the typed text, ignoring case and accents. The scope menu on its right reads "All meetings" or the folder being shown, with an up and down chevron, and lists every folder by its path, the record sources when the device filter applies and "People", which opens the people directory with its "Meetings" and "People" switch. The iCloud sync button sits beside it.

Under the search field the Today band shows the current day, described in [today-overview.md](today-overview.md). It shows on the whole library and in a folder with a meeting today, and steps aside while a search is typed.

The rows arrive in day groups from `MeetingBrowserLogic.dayGroups`, each under a small gray uppercased header that reads "Today", "Yesterday", or the weekday, day and month of an older day. A meeting whose start time cannot be read keeps its own group at the end. Each row is one `MuesliListRow` of about 38 points: a 16 point icon for its state, the title, then the accessories that `MeetingsListLogic.accessories` returns: a coral "Recording", amber "Processing" or coral "Failed" tag, the device tag of a synced meeting, the folder path when the meeting sits outside the browsed folder, a small gray speaker symbol when the meeting keeps a saved recording the meeting page can play, the start time and the length. A Granola import shows no length.

In a window wide enough for the list and a 320 point pane, a detail pane on the right follows the selection: the title, status, date and length, the people, the folder and the template, then the notes, the agenda typed before the meeting or the transcript. A calendar event shows its time, guests and link host. A narrower window hides the pane, and a click on a row then opens the meeting as before.

The keyboard, the action bar and the action panel are described in [meetings-list-keyboard.md](meetings-list-keyboard.md). Return or a double click runs the selected row's primary action, "Open meeting", which calls `showMeetingDocument` and replaces the list with the meeting page. Escape on the meeting page goes back to the list while no text input holds the keyboard.

An empty folder shows "No meetings in this folder". An origin filter with no rows shows "No meetings from this Mac" or "No meetings from iPhone". `MeetingBrowserLogic.emptyStateActions` asks for "Clear filters" when the date range, the source or the search hides every row, and that button resets all three. A scope with no meeting at all offers "New meeting" and "Import audio" instead. Dropping an audio file on the page calls `importAudioFileFromURL`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 340: MeetingsView builds the search row, the Today band, the rows, the detail pane and the action bar |
| `native/muesli-native/sources/muesli-native-app/meetings-list-layout.swift` | Handler | line 30: MeetingsListLogic orders the selection and builds each row's accessories |
| `native/muesli-native/sources/muesli-native-app/meetings-list-layout.swift` | Handler | line 265: MeetingsDetailPane draws the pane that follows the selection |
| `native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | Shared | line 192: MuesliListRow draws the one-line row with its accessories and selection plate |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `showMeetingsHome` sets the selected folder and the route, and `showMeetingDocument` sets the selected meeting and the route |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks browser defaults, the route into a meeting document, the day groups, the title filter and the empty state actions |
| `native/muesli-native/tests/muesli-tests/meetings-list-layout-tests.swift` | Automated test | Checks the selection order, the row accessories and that the Meetings list trades the docked composer for the action bar |
| `native/muesli-native/tests/muesli-tests/meeting-detail-chrome-tests.swift` | Automated test | Checks the saved recording symbol on a row |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meetings-screen.md`
- Origin: fork-changed (meetings-list-review)

Related references:
- [meeting-filters.md](meeting-filters.md) - Filters and sorts the meeting list
- [meeting-detail.md](meeting-detail.md) - Shows notes, transcript and media for one meeting
- [today-overview.md](today-overview.md) - The Today band at the top of the list
- [meetings-list-keyboard.md](meetings-list-keyboard.md) - Keyboard selection, the action bar and the action panel
