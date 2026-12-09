---
title: "What's New in muesli"
description: "The What's New in muesli menu item opens the feature tour from the application menu or the menu bar icon menu."
trigger_phrases:
  - "what's new in muesli"
  - "whats new"
  - "feature walkthrough"
  - "new features tour"
version: 1.0.0.0
---

# What's New in muesli

## 1. OVERVIEW

The What's New in muesli menu item opens the feature tour from the application menu or the menu bar icon menu.

The user meets the menu item in the application menu and in the menu bar icon menu. It starts the latest feature tour.

---

## 2. HOW IT WORKS

`showWhatsNew` takes `FeatureTourCatalog.latest`, calls `beginFeatureTour` with the source set to manual and then calls `markOffered` on the tour store.

`beginFeatureTour` checks that the tour has steps and that onboarding is finished. It clears a pending invitation, opens the dashboard, sets `activeFeatureTour` and resets `featureTourStepIndex`. The first step is shown right away.

The tour shows a step at a time and lets the user move through it or skip it. Because `showWhatsNew` marks the tour offered, the automatic invitation does not offer the same tour again.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 1721: showWhatsNew starts the latest tour from the menu command |
| `native/muesli-native/sources/muesli-native-app/feature-tour.swift` | Shared | line 177: FeatureTourCatalog declares the latest tour steps |
| `native/muesli-native/sources/muesli-native-app/app-delegate.swift` | Handler | line 156: showWhatsNew forwards the application menu command |
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | Adds the menu bar menu item that calls the controller |
| `native/muesli-native/sources/muesli-native-app/feature-tour-view.swift` | Handler | Renders the tour steps and their controls |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 416: activeFeatureTour stores the active tour, and `featureTourStepIndex` on the next line stores its step |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/feature-tour-tests.swift` | Automated test | Covers the tour catalog, presentation policy and store |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/whats-new.md`
- Origin: upstream

Related references:
- [feature-tour.md](feature-tour.md) - Walks through the tour steps
- [app-menus.md](app-menus.md) - Holds the What's New command
