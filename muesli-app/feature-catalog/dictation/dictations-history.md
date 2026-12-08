---
title: "Dictations history"
description: "The dictation history lists past dictations by day with copy, expand and delete actions, plus source, app and date filters."
trigger_phrases:
  - "dictations history"
  - "dictation history"
  - "dictation filters"
  - "delete a dictation"
version: 1.0.0.0
---

# Dictations history

## 1. OVERVIEW

The dictation history lists past dictations by day with copy, expand and delete actions, plus source, app and date filters.

A user opens the "Dictations" screen to read text from an earlier recording and copy it again.

---

## 2. HOW IT WORKS

The screen reads `dictationRows` and groups the rows by the day of each `timestamp`. "TODAY" and "YESTERDAY" label the newest groups and an uppercase localized date labels older groups.

Each row shows the time and the text. A click on a row copies the text through `copyToClipboard` and the row shows "Copied". Long text offers "Show more" and "Show less". The delete button opens an alert titled "Delete Dictation" with the message "Are you sure you want to delete this dictation? This cannot be undone." and a "Delete" button that calls `deleteDictation`. A row with a computer use trace opens its details on a click instead. It has a "Copy CUA Trace" action.

The filter bar carries a date menu with "All time", "Last 2 days", "Last week", "Last 2 weeks", "Last month" and "Last 3 months". A range appears only after the oldest row reaches back far enough. A source picker with "All", "This Mac" and "From iPhone" appears when a companion device is known or synced mobile history exists. An app menu with "All apps" appears when the stored rows name target apps. When the list reaches the end, `loadMoreDictations` adds the next page while `hasMoreDictations` is true. With no matching row the screen shows an empty title such as "No dictations yet".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictations-view.swift` | Handler | line 7: DictationsView groups the stored rows by day and renders the header, filter bar, rows and empty state |
| `native/muesli-native/sources/muesli-native-app/dictation-row-view.swift` | Handler | `DictationRowView` renders a row with copy, expand and delete actions |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `loadMoreDictations`, `filterDictations` and `deleteDictation` page, filter and remove rows |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | `dictationRows`, `hasMoreDictations` and `dictationTargetApplications` hold the list state |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `deleteDictation` removes a stored row and its computer use trace |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks the dictation filters and the published history rows |
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Checks that `deleteDictation` removes the computer use trace and fails for a missing row |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/dictations-history.md`
- Origin: upstream

Related references:
- [failed-dictations.md](failed-dictations.md) - Recovers recordings that failed to finish
- [voice-notes.md](voice-notes.md) - Records a note into this list
