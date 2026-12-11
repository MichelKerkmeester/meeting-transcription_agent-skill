---
title: "Dashboard window"
description: "The dashboard window holds every muesli screen in one resizable window and brings the app forward when it opens."
trigger_phrases:
  - "dashboard window"
  - "open muesli window"
  - "main muesli window"
  - "open dashboard"
version: 1.0.0.0
---

# Dashboard window

## 1. OVERVIEW

The dashboard window holds every muesli screen in one resizable window and brings the app forward when it opens.

A person meets it as the main app window. The sidebar and the selected screen live inside it.

---

## 2. HOW IT WORKS

`RecentHistoryWindowController` builds the window once. Later calls order the same window to the front. `buildWindow` creates a titled, closable, miniaturizable and resizable window with `fullSizeContentView`, sets the minimum content size from `DashboardWindowLayout` and hosts `DashboardRootView`.

Opening the window applies the one dark appearance through `applyAppearance`, which sets `MuesliTheme.appKitAppearanceName` and the deep window background whatever macOS draws, calls `syncAppState` and activates the app. The controller counts open windows. `noteWindowOpened` switches the activation policy to `.regular` and `noteWindowClosed` returns it to `.accessory` when the last window closes.

A local key monitor asks `TranscriptFind.commandFTarget` where Command-F goes: to the find bar of an open meeting that has a transcript to search, and otherwise into `focusSearchField`, which opens the global search panel. Shift-Command-F always opens the global search panel. A meeting can open the window in the compact meeting presentation, where `DashboardWindowPlacement.compactTrailingFrame` places it at the top trailing corner of the screen. `applyThemeAppearance` reapplies that appearance without rebuilding the window.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/recent-history-window-controller.swift` | Handler | line 67: RecentHistoryWindowController builds the window, sets its placement and tracks open and close |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Provides `DashboardRootView` and the `DashboardWindowLayout` size limits |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Opens the window and updates the activation policy for open and closed windows |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/window-appearance-tests.swift` | Automated test | Opens a live `RecentHistoryWindowController`, checks `DashboardWindowPlacement.compactTrailingFrame` against display frames and checks that the window stays dark while the app is set to the light appearance |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/dashboard-window.md`
- Origin: fork-changed (dark-only-raycast)

Related references:
- [sidebar.md](sidebar.md) - The navigation column inside the window
- [settings-window.md](settings-window.md) - The settings screen that fills the window
