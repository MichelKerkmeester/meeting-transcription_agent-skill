---
title: "Global search panel"
description: "The global search panel searches dictations, meetings, commands, Quill, Cotypist, chats, recaps, screen history and vidshots from one field."
trigger_phrases:
  - "global search panel"
  - "search all history"
  - "search dictations and meetings"
  - "search screen history"
  - "find menu search"
version: 1.0.0.0
---

# Global search panel

## 1. OVERVIEW

The global search panel searches dictations, meetings, commands, Quill, Cotypist, chats, recaps, screen history and vidshots from one field.

A person opens the panel from the "Search" row at the top of the sidebar or from the "Find" menu command (Command-F), and the panel appears as a sheet over the dashboard. In this fork, a multi-word query matches a document that holds every word in any position, while a quoted run still requires its words to sit together.

---

## 2. HOW IT WORKS

The panel focuses a search field with the placeholder "Search all history…" on one 48 point line with a gray hairline under it. A small scope chip on the right of the field, "All kinds" with a down chevron, selects "All" or one kind: "Dictations", "Meetings", "Commands", "Quill", "Cotypist", "Screen history", "Chat", "Recaps" or "Vidshots". "People" after "Meetings" switches the list to meeting participants. `GlobalSearchScope` lists the choices and sets the request, so one menu replaces the row of chips that ran past the panel edge.

The period ("Any time", "Today", "Past 7 days" and "Past 30 days") is the action panel's "Date range…" page. "Filter by app…" in the action panel shows a row under the field with a text field of that placeholder, which narrows results by app name or bundle ID; the row stays while it filters, and also holds the way back from one person's meetings. `refreshResponse` and `refreshPeople` wait 200 milliseconds before a search when the caller asks for a debounce. Results are grouped under a small gray header per kind, "Meetings", "Dictations" and so on, in the order each kind's best result came back (`GlobalSearchRowLogic.groupedByKind`), and the arrow keys walk them in that order. A result is one `MuesliListRow` line that `GlobalSearchRowLogic` fills: the kind icon, the title (the kind name when the result has none), the excerpt on the same line, then the app name, "Text only" for a screen history row without media and the date as gray accessories. A person row shows the initials, the name and the email address.

Up and down move the selection and Return opens it, with a click to select and a double click to open. The action bar along the bottom shows the count ("3 results"), the Return action ("Open" or "Show meetings"), "Actions" with Command-K and "Close" with the `esc` key cap. The action panel lists "Open", "Back to people" and "Show more meetings" when they apply, then "Search in…" and "Date range…" pages that pick the scope and the period; a preview offers "Copy text" and "Back to results". While the panel is open it takes the arrows, Return and Escape, and Escape steps back a page before it closes. The search field keeps every other key, and `GlobalSearchShortcuts` holds no key a menu item owns. For a normal search, a result whose title holds every query term sorts before the rest, and the rest sort by date.

Selecting a result resolves it against its source store. A dictation, Quill conversation or Cotypist session opens a text preview with "Copy text". A meeting opens the meeting document, a chat selects the saved chat, a screen history hit opens the capture, a vidshot opens the vidshot detail and a recap opens the daily recap. The panel rechecks the visible query every 5 seconds in `body` and refreshes when the database revision changes. When a source cannot be read, the panel names the unavailable sources and offers "Retry".

An excerpt tints the words the query matched, so a reader sees why a row came back. `SearchExcerptHighlight.terms` keeps the query words of two or more characters, lowercased, without duplicates and longest first, `SearchExcerptHighlight.ranges` finds each one without regard to case or accents and folds touching runs into one, and the panel paints those runs with a background fill rather than colored text, which keeps the excerpt in the secondary text role of the row.

A meeting row opens the meeting at the place the query matched. `MeetingSearchTarget.locate` looks in the notes before the transcript, because a summary is what the reader reads first, and hands back either the range to highlight in the notes or the words to put in the find bar of the transcript. When a rewritten summary no longer holds the whole phrase, the longest word of three or more letters carries the reader to the match instead. The request is spent once the meeting is shown, so a later visit opens the meeting the way it always did.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/global-search-panel.swift` | Handler | line 300: GlobalSearchPanel declares the panel, its request state and its result rows |
| `native/muesli-native/sources/muesli-native-app/global-search-layout.swift` | Shared | `GlobalSearchScope`, `GlobalSearchRowLogic` and `GlobalSearchActionLogic` define the scope menu, the one-line rows and the action panel |
| `native/muesli-native/sources/muesli-native-app/global-search-worker.swift` | Shared | `GlobalSearchWorker` checks database revisions and validates chat and recap sources |
| `native/muesli-native/sources/muesli-core/global-search-service.swift` | Shared | `GlobalSearchService` merges index hits with screen history and sorts them |
| `native/muesli-native/sources/muesli-core/global-search-index.swift` | Shared | `GlobalSearchIndex` maintains the full text index and quotes each query term |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Presents the panel as a sheet |
| `native/muesli-native/sources/muesli-native-app/sidebar-view.swift` | Handler | The sidebar "Search" row opens the panel |
| `native/muesli-native/sources/muesli-native-app/app-delegate.swift` | Handler | The "Find" menu item calls `focusSearchField` |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | Holds `globalSearchPresented` |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `focusSearchField` opens the history window and sets `globalSearchPresented` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/global-search-tests.swift` | Automated test | Checks multi-word matches, quoted phrases and literal operator text |
| `native/muesli-native/tests/muesli-tests/global-search-presentation-tests.swift` | Automated test | Checks person pagination, keyboard selection and stale search rejection |
| `native/muesli-native/tests/muesli-tests/global-search-worker-tests.swift` | Automated test | Checks source validation and screen catalog recovery |
| `native/muesli-native/tests/muesli-tests/global-search-layout-tests.swift` | Automated test | Checks the scope menu order and its request, the one-line rows, the count line, the panel actions, the keys and that no panel key belongs to a menu item |
| `native/muesli-native/tests/muesli-tests/search-excerpt-highlight-tests.swift` | Automated test | Checks the query terms, their ranges, the accent folding, the merged overlaps and the tinted text |
| `native/muesli-native/tests/muesli-tests/meeting-search-target-tests.swift` | Automated test | Checks where a meeting hit lands, which surface wins and the word that stands in for a gone phrase |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/global-search.md`
- Origin: fork-changed (global-search-terms-and-cli-search)

Related references:
- [search-results.md](search-results.md) - Shows dictation and meeting matches in two tabs
- [timeline.md](timeline.md) - Shows captured activity in day groups
