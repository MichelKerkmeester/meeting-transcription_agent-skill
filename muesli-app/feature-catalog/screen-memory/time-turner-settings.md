---
title: "Time Turner settings"
description: "Time Turner settings turn capture on or off and set the capture interval, the excluded apps and the storage limits."
trigger_phrases:
  - "time turner settings"
  - "screen history settings"
  - "capture interval"
  - "excluded apps"
version: 1.0.0.0
---

# Time Turner settings

## 1. OVERVIEW

Time Turner settings turn capture on or off and set the capture interval, the excluded apps and the storage limits.

A user meets the section in the Experimental pane of Settings and in a sheet that opens from the Time Turner gear button.

---

## 2. HOW IT WORKS

The section is titled "Time Turner". The "Screen history" row holds the `time_turner_enabled` control, or a "Set up…" button while capture is off. `TimeTurnerSetupView` walks through the introduction, the permission and the storage steps and ends with "Start Time Turner" or "Finish". A missing permission adds a "Capture needs permission" row with "Review access…".

The "Capture" subsection holds "Pause on inactivity" for `time_turner_pause_on_inactivity` and "Check screen every" for `time_turner_interval`. The "Excluded apps" subsection holds "Add app…", which opens an application picker, and a "Remove" button for each chosen bundle. The list is kept in `timeTurnerExcludedApps`.

The "Storage & retention" subsection holds "Keep screenshots for", "Keep searchable history for" and "Screenshot storage budget". "Screenshot storage" and "Available disk space" print `usedBytes` and `freeBytes`, and a note estimates the size per 8 active hours from `averageImageBytes` and `timeTurnerInterval`. "How retention works" expands three notes about screenshots, searchable text and recaps.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/time-turner-settings-view.swift` | Handler | line 13: TimeTurnerSettingsView draws the capture, exclusion and storage sections |
| `native/muesli-native/sources/muesli-native-app/time-turner-settings-view.swift` | Handler | line 179: TimeTurnerSetupView runs the introduction, permission and storage steps |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 2349: experimentalSettingsPane embeds the Time Turner section in Settings |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `time_turner_enabled`, `time_turner_pause_on_inactivity`, `time_turner_interval`, `time_turner_budget`, `time_turner_screenshot_retention` and `time_turner_history_retention` definitions |
| `native/muesli-native/sources/muesli-native-app/visual-memory-controller.swift` | Shared | line 210: updateSpace refreshes the free byte count |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-settings-tests.swift` | Automated test | Checks that a reduction of `time_turner_screenshot_retention` and the other Time Turner limits asks for confirmation |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/time-turner-settings.md`
- Origin: upstream

Related references:
- [time-turner-retention.md](time-turner-retention.md) - How long screenshots and history stay
- [time-turner-exclusions.md](time-turner-exclusions.md) - Apps that are skipped during capture
