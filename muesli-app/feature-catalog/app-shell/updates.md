---
title: "App updates"
description: "The app checks for application updates through Sparkle and installs a chosen update."
trigger_phrases:
  - "app updates"
  - "check for updates"
  - "sparkle updater"
  - "update muesli"
version: 1.0.0.0
---

# App updates

## 1. OVERVIEW

The app checks for application updates through Sparkle and installs a chosen update.

The user meets the updater in the application menu, in the menu bar icon menu and on the "About" screen. The sidebar also marks the "About" row when an update is available or ready.

---

## 2. HOW IT WORKS

At launch `AppDelegate` reads `SUFeedURL` from its Info.plist. When the key is present and not empty, the app creates `SPUStandardUpdaterController` with `SparkleUpdateDelegate` as the updater and user-driver delegate. When no feed is configured, the app leaves the updater unset. In this fork the build writes an empty `SUFeedURL`, so the app creates no updater and "Check for Updates…" stays disabled.

The application menu and the menu bar icon menu offer "Check for Updates…". The item is enabled only when `updaterController` exists. Choosing it calls `checkForUpdates`, which waits for menu tracking to end through `afterMenuTracking` and then calls `updaterController.checkForUpdates(nil)`.

`SparkleUpdateDelegate` writes `SparkleUpdateStatus` changes into `sparkleUpdateStatus`. The "About" screen shows a banner for checking, busy, available, downloaded, installing, up to date, failed and disabled states. After an install-stage failure the delegate can show the "Update did not finish" alert with "Open Download Page" and "OK".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/app-delegate.swift` | Handler | line 418: SparkleUpdateDelegate reports update states and recovery guidance |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 6839: checkForUpdates starts the standard Sparkle check after menu tracking |
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | line 596: checkForUpdatesItem adds the menu bar update command |
| `native/muesli-native/sources/muesli-native-app/about-view.swift` | Handler | line 240: updateBanner renders the update status banner |
| `native/muesli-native/sources/muesli-native-app/sparkle-update-presentation.swift` | Shared | line 8: SparkleUpdatePresentation defers checks and finds updater windows |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 140: SparkleUpdateStatus declares the update states |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/update-failure-guidance-tests.swift` | Automated test | Covers failure classification, action routing and delegate status recovery |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/updates.md`
- Origin: fork-changed (local-build-settings)

Related references:
- [about-screen.md](about-screen.md) - Shows the update status banner
- [app-menus.md](app-menus.md) - Lists the Check for Updates command
