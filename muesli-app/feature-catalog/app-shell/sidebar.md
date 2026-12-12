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

The expanded sidebar shows the logo and the "muesli" name, with no greeting, then a "Search" row that opens the global search panel and shows its Command-F key cap. Rows are 28 points high (`SidebarMetrics.rowHeight`), one point apart, with 13 point labels, under small gray headers in sentence case from `SidebarSection`: "Library" holds "Meetings", "People" and "Dictionary", "Capture" holds "Timeline", "Time Turner", "Dictations" and "Vidshots", and "App" follows straight after with "Chat", "Models", "Shortcuts", "Settings" and "About". `SidebarOrder.sections` keeps the saved order inside each section, so "People" still follows "Meetings". Chat keeps its place in the saved order, so an order saved before it moved stays valid, and draws in the App section, where rows are fixed.

A row shows a gray count on its right where it has one: "Meetings" counts every meeting, each folder counts its own, "Dictations" counts the dictations and "Dictionary" its words. With the pointer over a row, the row shows the View menu key that opens it in place of its count, and its tooltip names the key: Command-1 "Dictations", Command-2 "Meetings", Command-3 "Timeline", Command-4 "Time Turner", Command-5 "Vidshots", Command-6 "People", Command-7 "Chat", Command-8 "Dictionary" and Command-9 "Models". `SidebarShortcuts` holds these keys and the View menu is built from the same list, so a hint always names a key that works. The "New" tags on "Time Turner", "Vidshots" and "Chat" stay until the screen is first opened and use the neutral gray tag, not the accent.

The "Meetings" row opens the whole library and carries its folders indented under it, each with its meeting count and a disclosure chevron for subfolders. With the pointer over the row, its count gives way to a chevron that folds the folders away and a plus button that creates a folder named "New Folder" and opens its rename field. A folder context menu offers "New Subfolder", "Rename" and "Delete", plus "Move to Top Level" on a subfolder.

Selecting a row sets `appState.selectedTab`. Timeline, Meetings and Chat route through controller methods such as `showTimelineHome`, `showMeetingsHome` and `showMeetingChatIndex`. The "People" row is a plain row, so it only sets `appState.selectedTab`. `SidebarToggleButton` collapses the sidebar to an icon rail, which keeps the screen icons in section order, their keys in the tooltips, and the search button. The column keeps its pinned leading edge, so no row is clipped on the left.

While a meeting records, the "Meetings" row carries a red dot and the time since the capture started, or the word "Paused" while the capture is paused, and the collapsed rail shows the dot on the "Meetings" icon because the rail has no room for the time. Selecting the row or the icon during a recording calls `openActiveMeetingNotes` and brings the live meeting back instead of leaving it for the list, so the row never hides the meeting that is still running.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/sidebar-view.swift` | Handler | line 35: SidebarView draws the expanded and collapsed sidebar and routes row selections |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Places the sidebar beside the detail content, shows the People page for the "People" row and toggles its collapsed state |
| `native/muesli-native/sources/muesli-native-app/sidebar-order.swift` | Shared | Supplies the saved tab order, the drag and drop reorder modifiers, `SidebarSection` with the three headers, `SidebarShortcuts` with the View menu keys and `SidebarRowAccessory` with the count or key a row shows |
| `native/muesli-native/sources/muesli-native-app/new-feature-badge.swift` | Shared | `NewFeatureBadge` draws the gray "New" tag |
| `native/muesli-native/sources/muesli-native-app/app-delegate.swift` | Handler | Builds the View menu items from `SidebarShortcuts` |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Provides the navigation methods for the timeline, meetings, chat and models rows, and `openSidebarDestination` for the View menu keys |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | Declares `DashboardTab` and `selectedTab` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/window-appearance-tests.swift` | Automated test | Hosts `SidebarView` with a long folder tree and checks `SidebarToggleButton` in the production dashboard |
| `native/muesli-native/tests/muesli-tests/sidebar-layout-tests.swift` | Automated test | Checks the sections and their saved order, drops and moves within a section, that every hint is a View menu key and the count or key a row shows |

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
