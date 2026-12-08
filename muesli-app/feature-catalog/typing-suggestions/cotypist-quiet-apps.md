---
title: "Keep suggestions quiet in apps"
description: "Cotypist keeps quiet in the applications the user adds to a list, where each app is its own saved setting."
trigger_phrases:
  - "keep suggestions quiet in apps"
  - "cotypist quiet apps"
  - "quiet in these apps"
  - "turn cotypist off in an app"
version: 1.0.0.0
---

# Keep suggestions quiet in apps

## 1. OVERVIEW

Cotypist keeps quiet in the applications the user adds to a list, where each app is its own saved setting.

The user meets the list in the "Cotypist" section of Settings under "Quiet in these apps". The recommended apps are password managers and editors with their own completions. The file panel adds any other app.

---

## 2. HOW IT WORKS

The "Quiet in these apps" row carries an "Add app" menu. The menu lists open apps first and ends with "Choose from Applications…", which opens a file panel for application bundles. Each app on the list appears as a chip with a remove button. The "Suggested" row offers the installed recommended apps. An empty list shows "On in every app".

Every candidate becomes a finite toggle whose ID is `cotypist_quiet_app.` plus the bundle identifier. The declarations carry the discovery group `cotypist_quiet_apps` and the label "Keep Cotypist quiet in an app", so app names stay private until the planner inspects the group. The setter adds the bundle identifier to `cotypistDisabledApps` or removes it. The chips and the recommended buttons both call `setSettingFromUI`, so the screen and voice take one validated path.

`CotypistService` reads the list on every request and refuses with a rejection before any model work, so no ghost appears. `CotypistQuietApps.candidates` builds the list from the apps already quiet, apps just chosen in the panel, installed recommended apps and open apps. `CotypistRunningAppsCache` refreshes the open set when an app launches, exits or comes forward.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/cotypist-quiet-apps.swift` | Shared | line 12: CotypistQuietApps builds the candidates from quiet, chosen, recommended and running apps |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 2164: cotypistQuietApps draws the chips, the add menu and the suggested apps |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares one `cotypist_quiet_app.` toggle per candidate and groups them for voice discovery |
| `native/muesli-native/sources/muesli-native-app/cotypist-service.swift` | Handler | Refuses a request from an app on the list before any model work |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Holds `cotypistDisabledApps` in `AppConfig` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-settings-tests.swift` | Automated test | Checks that running-app reads reuse the snapshot and that an unchanged refresh does not invalidate views |

---

## 4. SOURCE METADATA

- Group: Typing suggestions
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `typing-suggestions/cotypist-quiet-apps.md`
- Origin: upstream

Related references:
- [cotypist-suggestions.md](cotypist-suggestions.md) - The ghost text that the list suppresses
- [cotypist-setup.md](cotypist-setup.md) - Turning the input source on
