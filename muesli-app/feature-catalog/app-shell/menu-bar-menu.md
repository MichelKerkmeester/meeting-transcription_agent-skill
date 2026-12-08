---
title: "Menu bar menu"
description: "The menu bar menu opens the dashboard, controls meeting recording, switches models and reaches settings and updates."
trigger_phrases:
  - "menu bar menu"
  - "status bar menu"
  - "menu bar recording controls"
  - "switch dictation model from menu bar"
version: 1.0.0.0
---

# Menu bar menu

## 1. OVERVIEW

The menu bar menu opens the dashboard, controls meeting recording, switches models and reaches settings and updates.

A person clicks the menu bar icon to reach it. The menu is rebuilt each time it opens.

---

## 2. HOW IT WORKS

`StatusBarController` owns an `NSStatusItem` and an `NSMenu`. Its `menuNeedsUpdate` callback runs `rebuildMenu`, so the rows reflect the current recording state and the current model selection whenever the menu opens. `CalendarMenuMeetingPayload` carries a calendar event into the event submenu.

When `visibleUpcomingCalendarEvents` holds events, the menu starts with them. Events that start soon get a heading with the time until them, and later events are grouped by day under "Today", "Tomorrow" or a dated heading. Each event row carries a submenu with "Record Meeting" and "Hide from muesli". Below the calendar section, the first item opens the dashboard. While a meeting records the menu shows "Pause Meeting Recording" or "Resume Meeting Recording", "Stop Meeting Recording", "Discard Meeting Recording..." and the screen recording controls. Otherwise it shows "Start Meeting Recording".

Below those rows sit the "Recent Dictations", "Dictation Model", "Meetings Backend" and "Time Turner" submenus, plus the cleanup model submenu. "Recent Dictations" copies a stored dictation through `copyRecentDictation`. The model submenus change the active dictation, cleanup and meeting models through the controller. The bottom holds "Settings…", "What's New in muesli", "Check for Updates…" and "Quit".

### Settings

`showHotkeyInMenuBar` adds the dictation hotkey cue beside the icon. `showNextMeetingInMenuBar` adds the next meeting title later today. When the start is close, it also adds the time until it. A green capture dot appears while `ambientIndicatorActive` is true.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | line 43: StatusBarController owns the status item and rebuilds the menu each time it opens |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Implements the dashboard, recording, model and settings actions that the menu items call |
| `native/muesli-native/sources/muesli-native-app/menu-bar-icon-renderer.swift` | Shared | Draws the status item image and builds the status title |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores the `showHotkeyInMenuBar` and `showNextMeetingInMenuBar` preferences |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/qol-tests.swift` | Automated test | Checks the `showHotkeyInMenuBar` default and its JSON round trip |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/menu-bar-menu.md`
- Origin: upstream

Related references:
- [menu-bar-icon.md](menu-bar-icon.md) - Chooses the symbol that opens this menu
- [dashboard-window.md](dashboard-window.md) - The window that the top item opens
