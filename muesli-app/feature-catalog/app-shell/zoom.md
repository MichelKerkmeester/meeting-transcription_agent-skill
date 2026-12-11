---
title: "Main window zoom"
description: "The View menu zooms the main window like a browser, from 67 to 200 percent, and the app remembers the level."
trigger_phrases:
  - "main window zoom"
  - "zoom in"
  - "zoom out"
  - "actual size"
  - "zoom level"
version: 1.0.0.0
---

# Main window zoom

## 1. OVERVIEW

The View menu zooms the main window like a browser, from 67 to 200 percent, and the app remembers the level.

A user meets it in the **View** menu, or through Command-= and Command-Shift-= to zoom in, Command-minus to zoom out and Command-0 for actual size.

---

## 2. HOW IT WORKS

### The View menu

`addZoomItems` adds a separator and four items to the **View** menu, below **Dictations** and **Meetings**. "Zoom In" is shown with Command-+, which a US layout types as Command-Shift-=, and a hidden alternate item with the same action takes Command-= without Shift, as browsers do. "Zoom Out" takes Command-minus and "Actual Size" takes Command-0. A disabled item below them reads "Zoom Level: N%", and `menuNeedsUpdate` sets its title to the current level each time the menu opens. None of the items is titled "Zoom", which stays the resize command of the **Window** menu.

`validateMenuItem` disables "Zoom In" at 200 percent, "Zoom Out" at 67 percent and "Actual Size" at 100 percent. AppKit validates key equivalents too, so the shortcuts stop at the same ends.

### The steps and the stored level

`MuesliZoomStep` holds the ladder 67, 75, 80, 90, 100, 110, 125, 150, 175 and 200 percent, and a step moves one rung at a time. `MuesliZoom` writes the new step to UserDefaults under `dashboard.zoom.v1`, never to the settings file, and posts `MuesliZoomDidChange`. At launch a missing value, a value that is not a number or a value that is not on the ladder opens at 100 percent.

### What scales

`MuesliTheme` reads every type, spacing and corner token through `MuesliMetrics.live`, which multiplies its base size by the zoom factor, and `rem` scales the point literals of the views. Text, icons, spacing, corners, and the sheets and popovers the main window opens all follow the level. At 100 percent the factor is exactly 1, so every size is what it was before the zoom existed. System text styles are resized from their own AppKit font. Native controls cannot scale continuously, so `controlSize` steps them up or down through the control sizes: one size up from 125 percent, two from 175 percent and one size down at 75 percent and below.

The Agent terminal resizes its font to the level. Its view and its shell stay, the terminal grid reflows and the shell is told its new size, and a text selection in the terminal is cleared. The notes editor restyles its text for the new level without touching the text, the selection or the undo stack. During an input method composition it waits until the composition ends.

A zoom change rebuilds no view, so drafts, scroll offsets, open sheets, focus and a running recording stay as they were. An open Time Turner focus viewer takes the new size in place: `reflow` moves its frame and writes the size to the `TimeTurnerFocusSize` the explorer reads, so the moment on screen stays.

Image previews drawn in rem frames decode at a pixel budget that `zoomedPixelBudget` grows with the level, and the budget is part of the cache key, so a thumbnail stays sharp at 200 percent. The large Time Turner preview is framed by the window, which the screen caps at every level, so it keeps its fixed budget. The chat message bubble from `ai-elements-swift` takes its padding and corner radius through the theme's `metric`, which the main window maps to `rem`. The large Granola export guide grows with the level, and when it is wider than its sheet allows it scrolls inside the sheet.

When the sidebar column is shorter than its header, its footer and a few rows, the whole column scrolls as one, so every row stays reachable at 200 percent on a laptop. A taller column keeps the fixed footer it has at 100 percent.

### What stays at 100 percent

The menu bar menu, the notch pill, the floating indicators, the floating transcript panel and the permission guides stay at 100 percent. Their hosts set `muesliZoomExempt`, and the shared controls inside them read `MuesliMetrics.fixed`. The Insights share card always renders at 100 percent, so its exported image is the same at every level.

### The window minimum

The main window's minimum content size is 520 by 600 points at 100 percent. At a larger level `MuesliZoomWindowSizing.contentSize` multiplies it by the factor and caps each side at 90 percent of the visible screen, and the minimum never drops below the base. When the window is smaller than the new minimum it grows to it, keeps its top edge and stays on the visible screen. The window applies the rule again when it moves to another screen. The setup window and the Vidshot captures window follow the same level and the same rule, and the Vidshot captures window first opens at its zoomed 760 by 560 design size.

A sheet or popover the main window opens is capped by `sheetContentSize` at 90 percent of the screen and at the window's own content size, which the dashboard publishes as `zoomPresentingContentSize`, so a zoomed sheet never hangs over the edge of its window. It never drops below its size at 100 percent.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/app-delegate.swift` | Handler | line 381: addZoomItems adds Zoom In with its unshifted alternate, Zoom Out, Actual Size and the level item to the View menu |
| `native/muesli-native/sources/muesli-native-app/app-delegate.swift` | Handler | line 167: validateMenuItem disables the zoom commands at the ends of the ladder and Actual Size at 100 percent |
| `native/muesli-native/sources/muesli-native-app/muesli-zoom.swift` | Shared | line 11: MuesliZoomStep holds the ladder of steps and the factor of each |
| `native/muesli-native/sources/muesli-native-app/muesli-zoom.swift` | Shared | line 31: MuesliZoom keeps the current step, stores it under dashboard.zoom.v1 and posts the change |
| `native/muesli-native/sources/muesli-native-app/muesli-zoom.swift` | Shared | line 65: MuesliZoomWindowSizing scales a window minimum and caps it at 90 percent of the screen |
| `native/muesli-native/sources/muesli-native-app/muesli-zoom.swift` | Shared | line 73: zoomedPixelBudget grows a preview decode budget with the level and never below the base |
| `native/muesli-native/sources/muesli-native-app/muesli-zoom.swift` | Shared | line 89: sheetContentSize caps a zoomed sheet at the screen share and at the presenting window |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Shared | line 61: zoomPresentingContentSize carries the main window's content size to its sheets |
| `native/muesli-native/sources/muesli-native-app/feedback-capture-window-controller.swift` | Handler | line 17: initialContentSize opens the Vidshot captures window at its zoomed design size |
| `native/muesli-native/sources/muesli-native-app/granola-import-view.swift` | Handler | line 152: guideLayout widens the Granola guide with the level and scrolls it when the sheet is narrower |
| `native/muesli-native/sources/muesli-native-app/time-turner-focus-presenter.swift` | Handler | line 131: reflow resizes an open focus viewer after a zoom without rebuilding it |
| `native/muesli-native/sources/muesli-native-app/sidebar-view.swift` | Handler | line 330: pinnedFooterMinimumHeight is the column height below which the sidebar scrolls as one |
| `native/ai-elements-swift/sources/ai-elements-swift/ai-elements-theme.swift` | Shared | line 18: metric maps a design size of the message bubble to the host's zoomed size |
| `native/muesli-native/sources/muesli-native-app/muesli-theme.swift` | Shared | line 14: MuesliMetrics scales the type, spacing and corner tokens by the zoom factor |
| `native/muesli-native/sources/muesli-native-app/muesli-theme.swift` | Shared | line 48: controlSize steps a native control through the control sizes |
| `native/muesli-native/sources/muesli-native-app/muesli-theme.swift` | Shared | line 126: rem scales a point literal of a view by the zoom factor |
| `native/muesli-native/sources/muesli-native-app/recent-history-window-controller.swift` | Handler | line 156: applyZoom raises the main window minimum after a zoom and on a screen change |
| `native/muesli-native/sources/muesli-native-app/agent-terminal-view.swift` | Handler | line 54: applyZoom resizes the terminal font and keeps the view and its shell |
| `native/muesli-native/sources/muesli-native-app/markdown-rich-text-editor.swift` | Handler | line 195: applyZoom restyles the notes editor and keeps its text, selection and undo stack |
| `native/muesli-native/sources/muesli-native-app/insights-share-view.swift` | Handler | line 280: InsightsShareCard draws the exported card at fixed sizes |
| `native/muesli-native/sources/muesli-native-app/floating-meeting-transcript-panel.swift` | Handler | line 306: muesliZoomExempt keeps the floating transcript panel at 100 percent |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-zoom-tests.swift` | Automated test | Checks the ladder, its ends, the stored level and that a missing or unknown value opens at 100 percent |
| `native/muesli-native/tests/muesli-tests/zoom-menu-tests.swift` | Automated test | Checks the View menu items with their key equivalents, their enabled state at the ends, the level item and that Command-= and Command-Shift-= reach Zoom In |
| `native/muesli-native/tests/muesli-tests/muesli-metrics-tests.swift` | Automated test | Checks rem and the tokens at 100 percent and when zoomed, the control size steps, the window minimum with its 90 percent cap and the exempt surfaces |
| `native/muesli-native/tests/muesli-tests/muesli-zoom-global-tests.swift` | Automated test | Checks that a live zoom sizes a hosted view as a fresh view at that level and that a fixed view keeps its size |
| `native/muesli-native/tests/muesli-tests/muesli-zoom-state-global-tests.swift` | Automated test | Checks that a zoom keeps drafts, scroll positions, an open sheet, the recording state and the Agent terminal shell, and that exempt surfaces draw the same at 100 and 200 percent |
| `native/muesli-native/tests/muesli-tests/zoom-preview-budget-tests.swift` | Automated test | Checks the preview budget at 100 and 200 percent, that it never shrinks and that two budgets never share a cache key |
| `native/muesli-native/tests/muesli-tests/zoom-sheet-fit-tests.swift` | Automated test | Checks that every zoomed sheet fits its presenting window at 175 and 200 percent and keeps its size at 100 percent |
| `native/muesli-native/tests/muesli-tests/feedback-window-zoom-tests.swift` | Automated test | Checks the Vidshot captures window opening size at 100 and 200 percent and its screen cap |
| `native/muesli-native/tests/muesli-tests/granola-guide-zoom-tests.swift` | Automated test | Checks the Granola guide widths and when it scrolls |
| `native/muesli-native/tests/muesli-tests/ai-bubble-zoom-tests.swift` | Automated test | Checks that the bubble padding follows the theme metric and that the default metric is the identity |
| `native/muesli-native/tests/muesli-tests/time-turner-focus-zoom-tests.swift` | Automated test | Checks the focus viewer size, its floor, its frame and that a reflow writes the new size |
| `native/muesli-native/tests/muesli-tests/markdown-editor-zoom-tests.swift` | Automated test | Checks that rescaling the notes editor keeps its markdown, headings, selection and undo stack and waits for an input method composition to end |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/zoom.md`
- Origin: fork-added (main-window-zoom)

Related references:
- [app-menus.md](app-menus.md) - The View menu that holds the zoom commands
- [theme.md](theme.md) - The theme tokens that the zoom scales
- [dashboard-window.md](dashboard-window.md) - The main window whose minimum grows with the zoom
