---
title: "Feature tour"
description: "The feature tour dims the dashboard, points a callout at one control per step and walks the user through the steps of the latest tour."
trigger_phrases:
  - "feature tour"
  - "take the tour"
  - "what's new walkthrough"
  - "replay the feature tour"
  - "walkthrough callout"
version: 1.0.0.0
---

# Feature tour

## 1. OVERVIEW

The feature tour dims the dashboard, points a callout at one control per step and walks the user through the steps of the latest tour.

A user meets it as an invitation after an app launch, or starts it again from the menu bar item "What's New in muesli". Each step moves the dashboard to the screen that holds the described control.

---

## 2. HOW IT WORKS

### The invitation

At launch the controller asks `FeatureTourStore.automaticTour` for a tour. The store compares `AppIdentity.marketingVersion` with `FeatureTourCatalog.latest` through `FeatureTourPresentationPolicy.shouldPresentAutomatically` and keeps its version markers under the keys `featureTour.lastLaunchedVersion` and `featureTour.lastPresentedVersion`. The offer is skipped until onboarding is complete and while `canRunMainApp` is false. When the offer stands, the controller sets `pendingFeatureTourInvitation` and the dashboard shows `FeatureTourInvitationView` with the buttons "Take the Tour" and "Skip".

### The steps

`acceptFeatureTourInvitation` starts the tour at the first step and calls `navigateToFeatureTourStep`, which switches the dashboard to the route of the step target: a settings pane, a tab or a Models category. Each `FeatureTourStep` carries an eyebrow text, a title, a message, an icon and an optional target. `FeatureTourOverlay` dims the page, cuts a hole around the target frame reported by `FeatureTourTargetPreferenceKey` and places the callout with `FeatureTourCalloutLayout.position`. A target that has no frame yet gets the centered callout.

### Moving through the tour

The callout shows the step position, a "Skip" button, a "Back" button from the second step onward and a "Next" button that becomes "Done" on the last step. "Back" and "Next" run `showPreviousFeatureTourStep` and `showNextFeatureTourStep`. "Done" runs `completeFeatureTour`, which returns the user to the timeline, and the close button, whose help text reads "End walkthrough", runs `dismissFeatureTour`. The menu bar item "What's New in muesli" calls `showWhatsNew`, starts the same tour and marks it as offered with `markOffered`. The overlay leaves the highlighted control clickable, so native popup menus inside the spotlight still open.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/feature-tour-view.swift` | Handler | line 203: FeatureTourOverlay dims the page and places the step callout |
| `native/muesli-native/sources/muesli-native-app/feature-tour.swift` | Shared | Declares `FeatureTour`, `FeatureTourStep`, `FeatureTourTarget`, the catalog and the presentation policy |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Hosts the invitation and the overlay above the dashboard content |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Offers, starts, advances and ends the tour |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | Declares the tour state on `AppState` |
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | Adds the menu bar item that replays the tour |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/feature-tour-tests.swift` | Automated test | Exercises `FeatureTourCatalog`, `FeatureTourCalloutLayout`, `FeatureTourHitRegions` and `FeatureTourPresentationPolicy` |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/feature-tour.md`
- Origin: upstream

Related references:
- [whats-new.md](whats-new.md) - The What's New window
- [sidebar.md](sidebar.md) - The dashboard sidebar
