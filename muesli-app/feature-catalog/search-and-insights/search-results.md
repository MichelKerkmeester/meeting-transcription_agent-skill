---
title: "Search results view"
description: "The search results view shows dictation and meeting matches in two tabs and opens a meeting from its row."
trigger_phrases:
  - "search results view"
  - "search results"
  - "search dictations"
  - "search meetings"
  - "clear search"
version: 1.0.0.0
---

# Search results view

## 1. OVERVIEW

The search results view shows dictation and meeting matches in two tabs and opens a meeting from its row.

The dashboard shows the view in place of the selected tab while a search query is active. A person reviews the matches, copies a dictation or opens a meeting. An opened meeting shows its detail page while the query stays active.

---

## 2. HOW IT WORKS

### Results and tabs

`performSearch` trims the query, waits 250 milliseconds and fills `searchResultDictations` and `searchResultMeetings` from `searchDictations` and `searchMeetings`. An empty query clears both arrays. The view reads the arrays from `AppState`.

The header holds the two tabs "Dictations" and "Meetings" with a count badge on each and a "Clear" button that calls `clearSearch`. The "Dictations" tab is selected first. When both arrays are empty the view shows a "No results for" line with the query in quotes. An empty tab shows "No matching" followed by the kind.

### Rows

A dictation row shows the start time and up to three lines of the raw text with the query highlighted. `snippetText` starts 60 characters before the first case-insensitive match and ends 60 characters after it. A text without a match shows its first 120 characters. Hovering reveals copy buttons, and a click copies the raw text. A dictation with a computer use trace also offers a trace copy button.

A meeting row shows the title, the start time and the duration, plus a two-line snippet from the formatted notes or the raw transcript when one of them holds the query. A click calls `showMeetingDocument`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/search-results-view.swift` | Handler | line 12: SearchResultsView declares the two-tab results view and its rows |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `performSearch` fills the result arrays and `clearSearch` empties them |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `searchDictations` and `searchMeetings` read the matching records |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | Holds `searchQuery`, `searchResultDictations` and `searchResultMeetings` |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Shows the view while a search is active |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Checks that `searchDictations` returns matches from text and computer use traces |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/search-results.md`
- Origin: upstream

Related references:
- [global-search.md](global-search.md) - Searches all local history from one field
- [timeline.md](timeline.md) - Shows all captured activity in one feed
