---
title: "Time Turner screen history"
description: "Time Turner shows the screen history saved on this Mac and moves between History, Recap and To-dos."
trigger_phrases:
  - "time turner screen history"
  - "time turner"
  - "browse screen history"
  - "time turner tabs"
version: 1.0.0.0
---

# Time Turner screen history

## 1. OVERVIEW

Time Turner shows the screen history saved on this Mac and moves between History, Recap and To-dos.

A user opens it from the dashboard sidebar and steps through days to look at an earlier one.

---

## 2. HOW IT WORKS

The page draws the title "Time Turner" and three tabs: "History", "Recap" and "To-dos". A tab sets `timeTurnerSection`, one of the `TimeTurnerSection` cases `history`, `recap` or `todos`. History mounts `MemoryExplorerView`, Recap mounts `TimeTurnerRecapView` for the chosen day and To-dos mounts `TimeTurnerTodosView`.

The day strip holds a "Previous day" button, a "Choose history date" button that opens a date picker and a "Next day" button. The strip stops at today and at `earliestDay`, which is the earlier of `captureReadyAt` and now. It is not shown on the To-dos tab.

`TimeTurnerControls` sits beside the title. It prints `ambientStatus`, offers "Set up Time Turner" while `timeTurnerEnabled` is off, offers a pause and resume button once capture is on and opens `TimeTurnerSettingsView` in a sheet from its gear button.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/time-turner-page.swift` | Handler | line 8: TimeTurnerPage builds the page, the three tabs and the shared day strip |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 364: TimeTurnerSection lists the sections the page switches between |
| `native/muesli-native/sources/muesli-native-app/time-turner-view.swift` | Handler | line 104: TimeTurnerControls shows the capture status and opens the settings sheet |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Shows `TimeTurnerPage` when the `timeTurner` dashboard tab is selected |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/global-search-presentation-tests.swift` | Automated test | Sets `timeTurnerShowsRecap`, the Recap switch over `timeTurnerSection`, and checks that opening a capture returns the page to History |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/time-turner.md`
- Origin: upstream

Related references:
- [memory-explorer.md](memory-explorer.md) - Scrubs through the captures of one day
- [time-turner-recaps.md](time-turner-recaps.md) - Writes a recap for a day
