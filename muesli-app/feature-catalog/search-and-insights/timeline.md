---
title: "Timeline"
description: "The timeline shows dictations, meetings, Quill conversations, Cotypist sessions and vidshots in one day-grouped feed with search and filters."
trigger_phrases:
  - "timeline"
  - "search activity"
  - "activity feed"
  - "filter timeline"
  - "load more results"
version: 1.0.0.0
---

# Timeline

## 1. OVERVIEW

The timeline shows dictations, meetings, Quill conversations, Cotypist sessions and vidshots in one day-grouped feed with search and filters.

A person opens the Timeline screen from the sidebar. Stat cards above the feed open the matching Insights section.

---

## 2. HOW IT WORKS

The screen opens with a "Timeline" page header and stat cards above the feed. The feed groups rows by day with "TODAY", "YESTERDAY" or a formatted date header. A row is a dictation, a meeting, a Quill conversation, a Cotypist session or a vidshot. Each row keeps its own actions to open, copy or delete.

A text field with the placeholder "Search activity…" and an "Activity" picker with "All activity", "Meetings", "Dictations", "Cotypist", "Quill" and "Vidshots" narrow the feed. The `task` waits 150 milliseconds, calls `searchTimeline`, shows `searchLimit` rows (50 at first) and offers "Load more results" for the next 50. A changed query or activity resets the page size.

The filter bar adds an origin picker, a target application menu, a "Privacy" control bound to `private_mode` and a date menu. The date menu offers "All time", "Last 2 days", "Last week", "Last 2 weeks", "Last month" and "Last 3 months". With private mode on, a note says that only meetings and their recordings are saved from new activity on this Mac and that Time Turner and Cotypist are paused. Without a search, an end marker loads the next page.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/timeline-view.swift` | Handler | line 11: TimelineView declares the day-grouped feed, search and filters |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `searchTimeline`, `loadMoreTimelineEntries` and `filterTimeline` fill and filter the feed |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | `timelineEntries` reads dictations, meetings, Quill, Cotypist and vidshot rows |
| `native/muesli-native/sources/muesli-core/storage-models.swift` | Shared | `TimelineEntry` defines the row cases |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Renders the Timeline tab |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks `TimelineSearchRequest` keeps rows for the same scope while the limit stays or grows |
| `native/muesli-native/tests/muesli-tests/feedback-capture-store-tests.swift` | Automated test | Checks `timelineEntries` paging, search and filters |
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Checks `timelineEntries` search text and offsets |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/timeline.md`
- Origin: upstream

Related references:
- [search-results.md](search-results.md) - Shows dictation and meeting matches in two tabs
- [insights.md](insights.md) - Shows the totals behind the stat cards
