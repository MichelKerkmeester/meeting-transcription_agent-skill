---
title: "Meetings list keyboard and actions"
description: "The Meetings list is driven from the keyboard: the arrow keys move a selection, Return runs its primary action, the action bar names it and Command-K opens every action."
trigger_phrases:
  - "meetings list keyboard"
  - "action panel"
  - "command k actions"
  - "action bar"
  - "command j chat"
version: 1.0.0.0
---

# Meetings list keyboard and actions

## 1. OVERVIEW

The Meetings list is driven from the keyboard: the arrow keys move a selection, Return runs its primary action, the action bar names it and Command-K opens every action.

The pieces are built once for every list screen. The Meetings list was the first screen to use them; a meeting page (see [meeting-detail.md](meeting-detail.md)) and the Timeline and Dictations lists use the same bar, panel and composer.

---

## 2. HOW IT WORKS

The selection walks the Today cards first, then every row in display order. Up and down move one step and stop at either end, from the search field as well as from no field, so typing in the search field and moving through the results need no mouse. `MuesliListSelection.reconciled` keeps the selection through a refresh: a surviving item stays selected and a removed one hands the selection to the item that took its place. A new search selects the first result. The search field takes the keyboard as the list appears.

`MuesliKeyRouting.command` decides which key presses the list takes. A key a menu item owns is never taken, so Command-period stays the Meeting menu's Stop Recording. A one-line field keeps typing and its editing keys and gives up only the arrows, Return, Escape and Command or Control shortcuts. The chat composer keeps every key except Command-J. Sheets, alerts and other windows never reach the list.

The action bar takes the bottom edge, 38 points tall: on the left the meeting count with an active date range, sort or source, such as "9 meetings", or a toast such as "Moved to Client projects" for three seconds; on the right "Move" with Shift-Command-M while a meeting is selected, the selected item's primary action with its Return key cap, "Ask" with Command-J and "Actions" with Command-K, the last ones in gray. A shortcut is one key cap, "⇧⌘M": Graphite with a white glyph, a Slate edge, a 4 point radius and the inset top highlight. The list opens with its first row selected, and Command-T selects the first card of the Today band.

Command-J opens the chat composer as a floating panel anchored to the right end of the action bar: the same "What's on your mind? Type / for skills." composer the other screens dock, with its skills and slash commands, in a raised panel with a strong edge, the large radius and a shadow. It floats over the list instead of pushing it up, and takes the caret. Command-J again or Escape closes it, from inside the composer too once it has no skill or mention menu open. It is one composer instance, folded away when closed, so a draft keeps its text, selection and undo history when the panel closes and between the list and a meeting page. The Timeline and Dictations lists fold it the same way (see [../search-and-insights/timeline.md](../search-and-insights/timeline.md)); search results and the people directory keep the docked composer.

Command-K opens the action panel above the bar: 330 points wide with a 12 point radius, a Slate edge and a deep shadow, its "Search actions…" field at the top under a hairline. It lists the selected item's actions and the screen's actions in groups split by a hairline, with icons and shortcuts, the highlighted row showing the Return key cap, and filters them by every word typed in its field. The arrow keys move its selection, Return runs it, Escape steps back a page or closes it. A meeting has "Open meeting" (Return), "Pause recording" and "Stop recording" (Command-period, shown and left to the menu) while it records, "Rename…" (Command-R), "Move to folder…" (Shift-Command-M, a page of Unfiled, every folder and "New folder…") and "Delete meeting…" (Control-X, coral, with the confirmation). A calendar event has its join actions, "Add to meetings", "Add to folder…" and "Hide from Today". The screen section has "New meeting" (Command-N), "Ask about meetings" (Command-J), "Import audio file…", "Import from Granola…", "Meeting templates…", "Sort order", "Date range", "Show people" and, with a filter on, "Clear filters". Every listed shortcut also works with the panel closed.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-list-keyboard.swift` | Shared | line 11: MuesliListSelection moves the selection and keeps it through a refresh |
| `native/muesli-native/sources/muesli-native-app/muesli-list-keyboard.swift` | Shared | line 43: MuesliKeyRouting decides which key presses a list takes |
| `native/muesli-native/sources/muesli-native-app/muesli-list-keyboard.swift` | Shared | line 95: MuesliKeyMonitor watches key presses in its own window |
| `native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | Shared | line 13: MuesliShortcut models a shortcut and checks the menu bar for it |
| `native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | Shared | line 400: MuesliActionBar draws the bottom edge |
| `native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | Shared | line 517: MuesliActionPanelLogic filters the actions and matches their shortcuts |
| `native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | Shared | line 633: MuesliActionPanel draws the action list and its filter field |
| `native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | Shared | line 555: MuesliActionPanelState keeps the open panel's pages, filter and selection for each screen |
| `native/muesli-native/sources/muesli-native-app/meetings-list-layout.swift` | Handler | line 164: MeetingsBottomEdge decides which control owns the bottom edge and names the list shortcuts |
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 842: actionSections builds the actions of the selected item and the screen |
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 1073: handleKey routes the list keys, the panel keys and the shortcuts |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | `bottomEdge` keeps the one composer mounted, folds it on the Meetings list and a meeting page, floats it as a panel and draws the action bar under it |
| `native/muesli-native/sources/muesli-native-app/meetings-list-layout.swift` | Shared | line 234: MeetingsListChrome shares the bar, the chat panel and the bar requests between the list and the dashboard |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-list-layout-tests.swift` | Automated test | Checks the selection, the key routing, that no list shortcut collides with the app menu, the panel filter and shortcuts, and that the composer stays reachable |
| `native/muesli-native/tests/muesli-tests/meeting-detail-chrome-tests.swift` | Automated test | Checks that the composer panel floats and folds back into the one composer, and the panel page stack |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/meetings-list-keyboard.md`
- Origin: fork-added (raycast-layout-pilot)

Related references:
- [meetings-screen.md](meetings-screen.md) - The Meetings list
- [today-overview.md](today-overview.md) - The Today band, the first section of the selection
- [../meeting-recording/quick-note.md](../meeting-recording/quick-note.md) - New meeting starts a quick note
