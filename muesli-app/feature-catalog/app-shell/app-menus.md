---
title: "Application menus"
description: "The app builds the macOS menu bar with the application menu and the Edit, View, Meeting and Window menus."
trigger_phrases:
  - "application menus"
  - "macos menu bar menus"
  - "edit menu"
  - "meeting menu"
  - "window menu"
version: 1.0.0.0
---

# Application menus

## 1. OVERVIEW

The app builds the macOS menu bar with the application menu and the Edit, View, Meeting and Window menus.

Every user meets these menus in the menu bar. Their commands open Settings, move between dashboard tabs, present the search field and act on the meeting in progress.

---

## 2. HOW IT WORKS

`applicationDidFinishLaunching` calls `installStandardEditMenu`. That method asks `standardMenus` for a main menu and a window menu, then assigns them to `NSApp.mainMenu` and `NSApp.windowsMenu`. The application menu holds "Settings…" with the comma key equivalent, "What's New in muesli", "Check for Updates…", the hide commands and the quit command.

The Edit menu holds "Undo", "Redo", "Cut", "Copy", "Paste", "Delete", "Select All" and "Find". "Find" calls `focusSearchField`, which opens the dashboard and presents the search field.

The View menu opens the "Dictations" tab with Command-1 and the "Meetings" tab with Command-2, then "Timeline" with Command-3, "Time Turner" with Command-4, "Vidshots" with Command-5, "People" with Command-6, "Chat" with Command-7, "Dictionary" with Command-8 and "Models" with Command-9. These come from `SidebarShortcuts`, the list the sidebar rows show as hints, and the last seven call `openSidebarDestination`, which lands where the sidebar row would. Below a separator it holds "Zoom In", "Zoom Out", "Actual Size" and a disabled "Zoom Level: N%" line, which [Main window zoom](zoom.md) describes. The Meeting menu stops the current recording with Command-period and discards a recording after confirmation. The Window menu holds "Minimize", "Zoom", "Close Window" and "Bring All to Front". `validateMenuItem` disables "Stop Recording" and "Discard Recording…" unless a meeting records and no modal window or attached sheet is open. It also disables "Check for Updates…" while `updaterController` is nil.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/app-delegate.swift` | Handler | line 237: standardMenus declares the menu tree with its titles and key equivalents |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Runs what the menu commands ask for: opens Settings, the dashboard tabs and the search field, starts the latest feature tour, checks for updates and stops or discards a meeting |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/standard-menu-shortcut-tests.swift` | Automated test | Checks the View, Window and Meeting items with their key equivalents. Checks that meeting commands stay disabled behind a sheet |
| `native/muesli-native/tests/muesli-tests/sidebar-layout-tests.swift` | Automated test | Checks that Command-1 to Command-9 each name one destination and that the View menu binds every one |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/app-menus.md`
- Origin: fork-changed (raycast-layout-search-sidebar)

Related references:
- [whats-new.md](whats-new.md) - The item that starts the latest feature tour
- [updates.md](updates.md) - The item that runs an update check
