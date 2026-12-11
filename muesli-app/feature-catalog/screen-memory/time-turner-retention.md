---
title: "Screenshot retention"
description: "Screenshot retention sets how long screenshots and searchable history stay before the app removes them."
trigger_phrases:
  - "screenshot retention"
  - "keep screenshots for"
  - "keep searchable history for"
  - "screenshot storage budget"
version: 1.0.0.0
---

# Screenshot retention

## 1. OVERVIEW

Screenshot retention sets how long screenshots and searchable history stay before the app removes them.

A user picks the limits under "Storage & retention" in Time Turner settings, and the app applies them while it runs.

---

## 2. HOW IT WORKS

Two settings hold the limits. `timeTurnerScreenshotRetention` defaults to "7" and the "Keep screenshots for" menu offers 1, 7, 14, 30 and 90 days plus "Until storage budget fills". `timeTurnerHistoryRetention` defaults to "30" and "Keep searchable history for" offers 7, 30, 90 and 365 days plus "Until I delete it". `timeTurnerRetentionPolicy` turns both strings into a `VisualMemoryRetentionPolicy` and treats "forever" as no limit.

`VisualMemoryRetentionPolicy` keeps each day count at 1 or more and the byte budget at 0 or more. `applyRetention` on `VisualMemoryStore` retires a whole archive chunk when a frame in it is older than `screenshotDays` or when the stored media passes `mediaBudgetBytes`, oldest chunks first. It deletes the capture rows whose time passes `historyDays`.

`TimeTurnerRetention` runs the store pass and then clears the recap rows and the meeting-chat evidence that pointed at the deleted captures. `maintainAmbientHistory` on `VisualMemoryController` runs that pass when the app starts, on a loop that sleeps 30 seconds and as soon as the policy changes, so a pass runs while capture is off.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2454: timeTurnerScreenshotRetention stores the screenshot limit the user picks |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 3158: timeTurnerRetentionPolicy converts the stored strings into a retention policy |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | line 306: applyRetention retires chunks and deletes expired capture rows |
| `native/muesli-native/sources/muesli-core/visual-memory-store.swift` | Shared | line 736: VisualMemoryRetentionPolicy holds the screenshot days, the history days and the byte budget |
| `native/muesli-native/sources/muesli-native-app/time-turner-recap-store.swift` | Shared | line 620: TimeTurnerRetention runs the store pass and then clears derived rows |
| `native/muesli-native/sources/muesli-native-app/visual-memory-controller.swift` | Shared | line 627: maintainAmbientHistory schedules the pass at start, on a loop and on a policy change |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Exposes "Keep screenshots for" and "Keep searchable history for" with their choices |
| `native/muesli-native/sources/muesli-native-app/time-turner-settings-view.swift` | Handler | Shows the two retention rows under "Storage & retention" |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/visual-memory-store-tests.swift` | Automated test | Calls `applyRetention` with explicit policies and checks which media and history survive |
| `native/muesli-native/tests/muesli-tests/time-turner-recap-tests.swift` | Automated test | Checks `timeTurnerScreenshotRetention` and `timeTurnerRetentionPolicy` round trips and that a disabled capture still runs retention |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/time-turner-retention.md`
- Origin: upstream

Related references:
- [time-turner-settings.md](time-turner-settings.md) - Where the limits are chosen
- [screen-history-capture.md](screen-history-capture.md) - How screen history is captured
