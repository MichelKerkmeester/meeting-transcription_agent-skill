---
title: "Sidebar navigation"
description: "The sidebar lists the app screens and the meeting folders and changes the screen when a person selects a row."
trigger_phrases:
  - "sidebar navigation"
  - "dashboard sidebar"
  - "meeting folders sidebar"
  - "collapse sidebar"
version: 1.0.0.0
---

# Sidebar navigation

## 1. OVERVIEW

The sidebar lists the app screens and the meeting folders and changes the screen when a person selects a row.

A person uses it inside the dashboard window. It can collapse to a narrow rail of icons.

---

## 2. HOW IT WORKS

The expanded sidebar shows the "muesli" name and a greeting when `userName` is set, then a "Search…" button that opens the global search panel with "⌘F". The row list comes from `SidebarOrder.tabs` with the saved order. By default it holds a "People" row between "Meetings" and "Chat". Footer rows open "Models", "Shortcuts", "Settings" and "About". A compact appearance control sits at the bottom.

The "Meetings" row expands a folder tree. "All Meetings" sits above the folders, and each folder shows its meeting count and a disclosure chevron for subfolders. The plus button creates a folder named "New Folder" and opens its rename field. A folder context menu offers "New Subfolder", "Rename" and "Delete", plus "Move to Top Level" on a subfolder.

Selecting a row sets `appState.selectedTab`. Timeline, Meetings and Chat route through controller methods such as `showTimelineHome`, `showMeetingsHome` and `showMeetingChatIndex`. The "People" row is a plain row, so it only sets `appState.selectedTab`. `SidebarToggleButton` collapses the sidebar to an icon rail, which keeps the screen icons and the search button.

While a meeting records, the "Meetings" row carries a red dot and the time since the capture started, or the word "Paused" while the capture is paused, and the collapsed rail shows the dot on the "Meetings" icon because the rail has no room for the time. Selecting the row or the icon during a recording calls `openActiveMeetingNotes` and brings the live meeting back instead of leaving it for the list, so the row never hides the meeting that is still running.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/sidebar-view.swift` | Handler | line 34: SidebarView draws the expanded and collapsed sidebar and routes row selections |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Places the sidebar beside the detail content, shows the People page for the "People" row and toggles its collapsed state |
| `native/muesli-native/sources/muesli-native-app/sidebar-order.swift` | Shared | Supplies the saved tab order and the drag and drop reorder modifiers. The default order puts the "People" row between "Meetings" and "Chat". |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Provides the navigation methods for the timeline, meetings, chat and models rows |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | Declares `DashboardTab` and `selectedTab` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/window-appearance-tests.swift` | Automated test | Hosts `SidebarView` with a long folder tree and checks `SidebarToggleButton` in the production dashboard |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/sidebar.md`
- Origin: fork-changed (people-page)

Related references:
- [sidebar-order.md](sidebar-order.md) - Changes the order of the sidebar rows
- [dashboard-window.md](dashboard-window.md) - The window that contains the sidebar
- [people-page.md](../meetings-library/people-page.md) - The People page that the "People" row opens
