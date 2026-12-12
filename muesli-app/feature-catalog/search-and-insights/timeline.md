---
title: "Timeline"
description: "The timeline shows dictations, meetings, Quill conversations, Cotypist sessions and vidshots in one day-grouped keyboard list of one-line rows, with search, filters and a gray line of figures."
trigger_phrases:
  - "timeline"
  - "search activity"
  - "activity feed"
  - "filter timeline"
  - "load more results"
  - "paste to front app"
version: 1.0.0.0
---

# Timeline

## 1. OVERVIEW

The timeline shows dictations, meetings, Quill conversations, Cotypist sessions and vidshots in one day-grouped keyboard list of one-line rows, with search, filters and a gray line of figures.

A person opens the Timeline screen from the sidebar. The search field is the top of the page and the first row sits right under it.

---

## 2. HOW IT WORKS

The page has no title. Its top row is a bare 48 point search bar with the placeholder "Search activity…", an activity scope chip beside it with "All activity", "Meetings", "Dictations", "Cotypist", "Quill" and "Vidshots", and the iCloud sync button. A gray line under it reads the figures that used to be four stat tiles, such as "6 day streak  18.2k words dictated  142 avg WPM  41 meetings" with the figures in white; each figure opens its Insights section. The same line carries the origin picker, the target application menu, the "Privacy" switch bound to `private_mode` and the date menu with "All time", "Last 2 days", "Last week", "Last 2 weeks", "Last month" and "Last 3 months". With private mode on, a note under it says that only meetings and their recordings are saved from new activity on this Mac and that Time Turner and Cotypist are paused.

The list groups rows by day under "Today", "Yesterday" or a date such as "Thursday, 9 October". Every row is one 36 point line: the start time on the left in gray tabular figures, an icon, the text as the title, and on the right the app and the kind ("Dictation", "Meeting", "Cotypist", "Quill" or "Vidshot") as gray tags, with a coral "Recording" or amber "Processing" tag and the length ("25m") on a meeting. A row has no buttons of its own.

Up and down move the selection from the search field or from no field. Return copies a dictation, the sentences of a Cotypist run or the last answer of a Quill conversation, and the action bar shows "Copied"; on a meeting it opens the meeting page and on a Vidshot the Vidshot. Command-Return pastes the text into the app that was in front before muesli: muesli hides, waits for that app and pastes with the paste shortcut of the dictation settings. Command-Y shows the full text, the computer use trace, every sentence or the whole Quill conversation under the row. Control-X deletes a dictation, a Quill conversation or a Vidshot, or removes a Cotypist run, behind a confirmation. Escape closes the composer first and then clears the search. Command-K opens the action panel with those actions and "Ask about activity" (Command-J), "Show activity", "Date range" and "Open insights"; a right click on a row offers the row's actions too. None of these keys belongs to a menu item.

The action bar takes the bottom edge: the item count on the left, then on the right "Paste to front app" with Command-Return while the selected row has text, the selected row's Return action, "Ask" with Command-J and "Actions" with Command-K. The composer folds behind Command-J as on the Meetings list. Until app formatting is set up or skipped, the bar carries the notice "Tip: format words per app" with "Set up" and a close button, which saves the skip.

The search waits 150 milliseconds, calls `searchTimeline`, shows `searchLimit` rows (50 at first) and offers "Load more results" for the next 50. A changed query or activity resets the page size. Without a search, an end marker loads the next page.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/timeline-view.swift` | Handler | line 13: TimelineView declares the search row, the figure line, the day-grouped rows and the bar content |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Shared | line 13: ActivityShortcuts names the list keys |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Shared | line 66: ActivityListLogic builds one row per activity and groups rows by day |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Shared | line 210: ActivityActionLogic lists the actions of a row |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Shared | line 280: ActivityKeyLogic routes the list keys |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Shared | line 325: ActivityStatsLogic writes the figures of the gray line |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Shared | line 375: ActivityNotice picks the notice of the action bar |
| `native/muesli-native/sources/muesli-native-app/activity-list-components.swift` | Shared | line 17: ActivityListModel keeps the selection, the panel, the toast and the delete confirmation |
| `native/muesli-native/sources/muesli-native-app/activity-list-components.swift` | Shared | line 134: ActivityRowView draws one row and its details |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `searchTimeline`, `loadMoreTimelineEntries`, `filterTimeline` and `pasteToFrontApp` fill, filter and paste |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `timelineEntries` reads dictations, meetings, Quill, Cotypist and vidshot rows |
| `native/muesli-native/sources/muesli-core/storage-models.swift` | Shared | `TimelineEntry` defines the row cases |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Renders the Timeline tab and draws the action bar with its notice |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/activity-list-layout-tests.swift` | Automated test | Checks the rows and accessories, the actions per kind, the keys against the app menu, the figures and the notice with its saved dismissal |
| `native/muesli-native/tests/muesli-tests/meetings-list-layout-tests.swift` | Automated test | Checks that the Timeline gives the bottom edge to the action bar |
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks `TimelineSearchRequest` keeps rows for the same scope while the limit stays or grows |
| `native/muesli-native/tests/muesli-tests/feedback-capture-store-tests.swift` | Automated test | Checks `timelineEntries` paging, search and filters |
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Checks `timelineEntries` search text and offsets |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/timeline.md`
- Origin: fork-changed (raycast-layout-timeline-dictations)

Related references:
- [search-results.md](search-results.md) - Shows dictation and meeting matches in two tabs
- [insights.md](insights.md) - Shows the totals behind the figures
- [../dictation/dictations-history.md](../dictation/dictations-history.md) - The Dictations list, built from the same rows
- [../meetings-library/meetings-list-keyboard.md](../meetings-library/meetings-list-keyboard.md) - The shared action bar, panel and composer
