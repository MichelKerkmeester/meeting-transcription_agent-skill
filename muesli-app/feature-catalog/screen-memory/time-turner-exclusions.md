---
title: "Excluded apps"
description: "Time Turner skips screen capture while an excluded app is frontmost and the menu bar can add the frontmost app to the exclusion list."
trigger_phrases:
  - "excluded apps"
  - "time turner exclusions"
  - "exclude an app"
  - "app exclusions"
version: 1.0.0.0
---

# Excluded apps

## 1. OVERVIEW

Time Turner skips screen capture while an excluded app is frontmost and the menu bar can add the frontmost app to the exclusion list.

You add apps from the Time Turner menu in the menu bar or from the "Excluded apps" section of Time Turner settings. You remove them in settings.

---

## 2. HOW IT WORKS

### From the menu bar

The Time Turner menu offers an item that starts with "Exclude" and names the frontmost app when that app is not yet excluded. `excludeTimeTurnerApp` adds the bundle identifier to `timeTurnerExcludedApps`, sorts the identifiers and saves them as a comma separated string.

### During capture

`VisualMemoryController` splits `timeTurnerExcludedApps` on commas, trims each bundle identifier and compares it with the frontmost app before a capture. A match sets `ambientStatus` to "Skipping this app" and clears the last fingerprint. The controller also skips its own bundle and the bundle identifiers for System Settings, Keychain Access, 1Password and 1Password 7.

### Settings

`TimeTurnerSettingsView` lists the saved bundles under "Excluded apps" with an icon and a name. "Add app…" opens an application picker and "Remove" deletes one entry. `saveExclusions` writes the remaining bundles back to `timeTurnerExcludedApps`. A note reads "Sensitive apps and private windows are skipped where detected. Pause before opening private content."

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | line 581: excludeTimeTurnerApp adds the frontmost app bundle to the exclusion list |
| `native/muesli-native/sources/muesli-native-app/visual-memory-controller.swift` | Handler | parses `timeTurnerExcludedApps` and skips a matching frontmost app |
| `native/muesli-native/sources/muesli-native-app/time-turner-settings-view.swift` | Handler | line 148: saveExclusions writes the edited exclusion list |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2489: timeTurnerExcludedApps stores the comma separated bundle identifiers |

### Validation And Tests

No test file names the symbols of this feature.

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/time-turner-exclusions.md`
- Origin: upstream

Related references:
- [time-turner.md](time-turner.md) - Time Turner screen history
- [screen-history-capture.md](screen-history-capture.md) - Screen history capture
