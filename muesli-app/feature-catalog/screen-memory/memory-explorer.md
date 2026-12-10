---
title: "Memory explorer"
description: "The memory explorer shows the screenshots captured on one day, the text captured with each one and a scrub track that moves through them."
trigger_phrases:
  - "memory explorer"
  - "scrub screen history"
  - "screen history scrubber"
  - "captured text"
version: 1.0.0.0
---

# Memory explorer

## 1. OVERVIEW

The memory explorer shows the screenshots captured on one day, the text captured with each one and a scrub track that moves through them.

A user meets it on the "History" tab of Time Turner and in a larger window when it is expanded.

---

## 2. HOW IT WORKS

For the selected day the explorer asks `VisualMemoryController` for the captures and keeps them in `TimeTurnerDaySnapshot`. The selected screenshot sits under a header. Inline it carries the source name, and in its own window it reads "Time Turner". The header also carries the "On this Mac" label.

The scrub track draws a bar per capture and an app icon where the app changes, leaving out an icon that would sit less than 30 points after the one before. Dragging moves the playhead and `VisualMemoryDayTimeline` chooses the capture nearest to it. A "Previous moment" and a "Next moment" button and the left and right arrow keys step one capture at a time, and the track reports "Gaps compressed" when `VisualMemoryScrubScale` shortens long pauses.

"Show captured text" opens a "Captured text" panel, with a "Copy text" button when the moment has text. The ellipsis menu holds "Forget this chunk…", which asks "Forget this recording chunk?" and then deletes the chunk. "Expand screen history" opens the explorer in its own window and "Search screen history" opens a popover with the field "Search captured text or window titles".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/time-turner-view.swift` | Handler | line 230: MemoryExplorerView draws the day, the scrub track and the capture panel |
| `native/muesli-native/sources/muesli-native-app/time-turner-day-snapshot.swift` | Shared | line 8: TimeTurnerDaySnapshot holds the captures loaded for one day |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | line 653: VisualMemoryDayTimeline picks the capture nearest to a playhead time |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | line 683: VisualMemoryScrubScale maps times onto the track and compresses long gaps |
| `native/muesli-native/sources/muesli-native-app/visual-memory-controller.swift` | Shared | line 25: VisualMemoryController loads the day and deletes a chunk |
| `native/muesli-native/sources/muesli-native-app/time-turner-focus-presenter.swift` | Handler | line 20: TimeTurnerFocusPresenter opens the explorer in its own window |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/visual-memory-store-tests.swift` | Automated test | Checks `VisualMemoryDayTimeline` day navigation and `VisualMemoryScrubScale` gap compression |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/memory-explorer.md`
- Origin: upstream

Related references:
- [time-turner.md](time-turner.md) - The page that hosts the explorer
- [screen-history-capture.md](screen-history-capture.md) - How screen history is captured
