---
title: "Dictations history"
description: "The dictation history lists past dictations by day as one-line keyboard rows under a search field: Return copies, Command-Return pastes into the front app, Command-Y shows the full text and Control-X deletes, plus source, app and date filters."
trigger_phrases:
  - "dictations history"
  - "dictation history"
  - "dictation filters"
  - "delete a dictation"
version: 1.0.0.0
---

# Dictations history

## 1. OVERVIEW

The dictation history lists past dictations by day as one-line keyboard rows under a search field: Return copies, Command-Return pastes into the front app, Command-Y shows the full text and Control-X deletes, plus source, app and date filters.

A user opens the "Dictations" screen to find text from an earlier recording and copy or paste it again.

---

## 2. HOW IT WORKS

The page has no title. A bare 48 point search bar with the placeholder "Search dictations…" tops it, with an "All apps" scope chip when the stored rows name target apps and the iCloud sync button; typing searches every stored dictation under the page's filters through `searchDictations`, 150 milliseconds after the last key. A gray line under it reads "0 day streak", "93 words dictated" and "73 avg WPM" with the figures in white, each opening its Insights section, and carries the source picker, the date menu and, when the setup chose voice notes, "Record Voice Note". Recordings to recover show above the list.

The screen reads `dictationRows` and groups them by the day of each `timestamp` under "Today", "Yesterday" or a date such as "Thursday, 9 October". Each dictation is one 36 point line: the time on the left in a 56 point column of gray tabular figures, the text as the title with no icon, and the target app on the right as a gray tag. A plain dictation names no kind; a voice note, a computer use command ("CUA" with its final status) or a Quill rewrite carries its kind as a gray tag, and a synced one its device.

Up and down move the selection and the first row is selected as the page opens. Return copies the text and the action bar shows "Copied". Command-Return pastes it into the app that was in front before muesli. Command-Y shows the whole text, and for a computer use command its trace, under the row. Control-X opens the alert titled "Delete Dictation" with the message "Are you sure you want to delete this dictation? This cannot be undone." and a "Delete" button that calls `deleteDictation`. Command-K lists these with "Copy CUA Trace" for a computer use command, then "Ask about dictations" (Command-J), "Record voice note", "Date range", "App formatting…" and "Open insights". A right click on a row offers the row's actions. Escape closes the composer first and then clears the search.

The action bar takes the bottom edge with the count and the active filters on the left, and "Paste to front app" with Command-Return beside the Return action while the selected row has text. In place of the count it carries the notice "Tip: format words per app" with a "Set up" button and a close button until app formatting is set up or skipped, then "Sync with iPhone or iPad" with the sync flow's button until it is closed; both closes are saved. The date menu offers "All time", "Last 2 days", "Last week", "Last 2 weeks", "Last month" and "Last 3 months"; a range appears only after the oldest row reaches back far enough. A source picker with "All", "This Mac" and "From iPhone" appears when a companion device is known or synced mobile history exists, and the "All apps" chip in the search bar when the stored rows name target apps. When the list reaches the end, `loadMoreDictations` adds the next page while `hasMoreDictations` is true. With no matching row the screen shows an empty title such as "No dictations yet".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictations-view.swift` | Handler | line 11: DictationsView declares the search row, the figure line, the rows, the empty state and the bar content |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Shared | line 66: ActivityListLogic builds the one-line row of a dictation and groups rows by day |
| `native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | Shared | line 210: ActivityActionLogic lists copy, paste, details, trace copy and delete |
| `native/muesli-native/sources/muesli-native-app/activity-list-components.swift` | Shared | line 17: ActivityListModel runs the keys, the actions and the delete confirmation |
| `native/muesli-native/sources/muesli-native-app/dictation-row-view.swift` | Handler | line 36: DictationDetailView shows the whole text and the computer use trace under a row |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `loadMoreDictations`, `searchDictations`, `filterDictations`, `deleteDictation` and `pasteToFrontApp` page, search, filter, remove and paste rows |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | `dictationRows`, `hasMoreDictations` and `dictationTargetApplications` hold the list state |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `deleteDictation` removes a stored row and its computer use trace |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/activity-list-layout-tests.swift` | Automated test | Checks the dictation row, its kinds and details, its actions, the keys and the notice order |
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks the dictation filters and the published history rows |
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Checks that `deleteDictation` removes the computer use trace and fails for a missing row |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/dictations-history.md`
- Origin: fork-changed (raycast-layout-timeline-dictations)

Related references:
- [failed-dictations.md](failed-dictations.md) - Recovers recordings that failed to finish
- [voice-notes.md](voice-notes.md) - Records a note into this list
- [../search-and-insights/timeline.md](../search-and-insights/timeline.md) - The Timeline list, built from the same rows
