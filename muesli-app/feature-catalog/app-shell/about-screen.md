---
title: "About screen"
description: "The About screen shows the app version, the update guidance, the support links, the analytics switch, the app data folder and the libraries the app credits."
trigger_phrases:
  - "about screen"
  - "about page"
  - "app version"
  - "app data directory"
  - "credits and acknowledgements"
version: 1.0.0.0
---

# About screen

## 1. OVERVIEW

The About screen shows the app version, the update guidance, the support links, the analytics switch, the app data folder and the libraries the app credits.

A user opens it from the sidebar row labelled "About" to read the version, to report a problem or to open the app data folder in Finder.

---

## 2. HOW IT WORKS

### App Info and updates

The "App Info" group holds a "Version" row with the value of `CFBundleShortVersionString` read from the app bundle and an "Updates" row with the text from `updateRowGuidance`. That text follows `appState.sparkleUpdateStatus`. It shows "Checking..." while the updater works and otherwise sends the user to the menu bar. Above the groups, `updateBanner` adds a coloured banner with a title and a message for the current updater state, such as "muesli is up to date" or "Updates are disabled". The page holds no install control of its own.

### Support and privacy

The "Support" group holds the "Donate" button, the "GitHub" button and the "Open Report" button. "Donate" opens the project donation page. "GitHub" opens the source repository. "Open Report" calls `openManualDiagnosticReport`, which runs `recordManualReport` and sets `pendingDiagnosticIncident` for a manual incident report. The same group has the row "Automatic issue reporting prompts" with a toggle bound to `enableAutomaticDiagnosticIssuePrompts` and the help text "Suggest an anonymized GitHub issue after an app error". Switching the toggle calls `setAutomaticDiagnosticIssuePrompts`, which writes the config value. Turning it off dismisses a pending prompt that is not a manual report.

The "Privacy" group holds the control from `anonymousAnalyticsDefinition`, labelled "Disable anonymous analytics", with a note that the change applies immediately on this Mac. The "Spread the Word" group appears only when `completedWordMilestone` returns a milestone for the words already dictated, and its "Post on X" and "LinkedIn" buttons call `openContributionSidebarShare`.

### Data and acknowledgements

The "Data" group prints the folder from `AppIdentity.supportDirectoryURL` under "App Data Directory". The "Open" button reveals that folder in Finder. The "Acknowledgements" group lists the speech, inference and font projects the app ships, each with a name and a one-line description.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/about-view.swift` | Handler | line 7: AboutView builds the groups, rows and buttons of the "About" page |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Shows the page for the sidebar item and passes the callbacks and the analytics control |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `openManualDiagnosticReport` and `setAutomaticDiagnosticIssuePrompts` change the report state and the config |
| `native/muesli-native/sources/muesli-native-app/diagnostic-incident-reporter.swift` | Shared | `recordManualReport` builds the manual incident and stores it on the app state |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | `anonymousAnalyticsDefinition` defines the "Disable anonymous analytics" control |
| `native/muesli-native/sources/muesli-native-app/contribution-milestone-prompt.swift` | Shared | `completedWordMilestone` decides whether the share group appears |
| `native/muesli-native/sources/muesli-native-app/app-identity.swift` | Shared | `supportDirectoryURL` supplies the folder shown in the "Data" group |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/update-failure-guidance-tests.swift` | Automated test | Reads the About view source and expects the menu bar guidance text and no in-app install controls |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/about-screen.md`
- Origin: upstream

Related references:
- [diagnostics.md](diagnostics.md) - Sends a diagnostic incident report
- [analytics-opt-out.md](analytics-opt-out.md) - Turns anonymous analytics off
