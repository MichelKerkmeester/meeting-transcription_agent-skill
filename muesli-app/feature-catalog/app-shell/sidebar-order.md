---
title: "Reorder sidebar items"
description: "A person drags sidebar rows or uses a context menu to change the order of the screens and the app keeps that order."
trigger_phrases:
  - "reorder sidebar items"
  - "sidebar order"
  - "move sidebar item"
  - "reset sidebar order"
version: 1.0.0.0
---

# Reorder sidebar items

## 1. OVERVIEW

A person drags sidebar rows or uses a context menu to change the order of the screens and the app keeps that order.

A person changes the order in the dashboard sidebar. The order survives a relaunch through the `dashboard.sidebar.order.v1` preference.

---

## 2. HOW IT WORKS

`SidebarOrder.tabs` splits the saved string into `DashboardTab` values, keeps the ids that are in `SidebarOrder.defaults`, drops duplicates and appends every missing default. `encode` joins the ids with commas. The value lives under `SidebarOrder.preferenceKey`, which is `dashboard.sidebar.order.v1`.

A row in `SidebarOrder.defaults` gets `SidebarDragSourceModifier` and `SidebarDropModifier`. Dragging shows a capsule marker above or below a row, and the drop calls `SidebarOrder.inserting`. The sidebar groups the rows under "Library" and "Capture", so a row moves within its own section: `SidebarOrder.acceptsDrop` keeps the marker and the drop off the rows of the other section, and "Move up" and "Move down" step to the neighbours `SidebarOrder.neighbors` finds in the same section. The context menu offers "Move up", "Move down" and "Reset sidebar order". Reset stores an empty string, which `SidebarOrder.tabs` turns back into the default order.

Rows outside `SidebarOrder.defaults` get no drag source and no reorder menu through `OptionalSidebarReorderModifier`. The move helpers animate with `MuesliMotion` and honor Reduce Motion.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/sidebar-order.swift` | Shared | line 11: SidebarOrder stores the saved order and computes moves and insertions |
| `native/muesli-native/sources/muesli-native-app/sidebar-view.swift` | Handler | Reads the saved order and applies the drag and context menu modifiers |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | Declares the `DashboardTab` ids that the order stores |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/window-appearance-tests.swift` | Automated test | Checks `SidebarOrder` restoration, moves, insertion boundaries and persistence |
| `native/muesli-native/tests/muesli-tests/sidebar-layout-tests.swift` | Automated test | Checks that a drop and a move stay within a section and that the neighbours come from the same section |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/sidebar-order.md`
- Origin: fork-changed (raycast-layout-search-sidebar)

Related references:
- [sidebar.md](sidebar.md) - The sidebar that shows the saved order
- [settings-window.md](settings-window.md) - The settings screen reached from the sidebar
