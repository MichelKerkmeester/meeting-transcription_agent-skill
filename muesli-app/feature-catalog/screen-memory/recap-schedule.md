---
title: "Scheduled recaps"
description: "Time Turner generates a daily recap at or after the hour you choose and shows a notification when the saved recap is ready."
trigger_phrases:
  - "scheduled recaps"
  - "automatic recap"
  - "generate at"
  - "daily recap schedule"
version: 1.0.0.0
---

# Scheduled recaps

## 1. OVERVIEW

Time Turner generates a daily recap at or after the hour you choose and shows a notification when the saved recap is ready.

You set it in the recap settings under "Automatic recap" and "Generate at".

---

## 2. HOW IT WORKS

### Schedule

`TimeTurnerDailySchedule` applies only when `timeTurnerEnabled` is on, `recapSchedule` is "previous" or "today" and the local hour has reached `recapScheduleHour`. It resolves the target to the start of the previous day or the current day and builds a slot key from the current day, the schedule and the hour.

### Clock

`configureRecapClock` starts a loop that calls `checkDailyRecap` and `checkTodoReminders` every 60 seconds while muesli runs. `checkDailyRecap` waits for the day's history, takes a lease in `TimeTurnerDailyAttempt` and retries a failed run with backoff. A saved recap produces the "Daily recap ready" notification with the "View recap" action.

### Settings

`RecapScheduleSettings` shows "Automatic recap" and shows "Generate at" when the mode is not off. The choices are "Off", "Previous day" and "Current day". Leaving "Off" sets `recapScheduleHour` to "18" for "Current day" and "8" for "Previous day". "Generate at" offers every hour.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/time-turner-daily-schedule.swift` | Shared | line 7: TimeTurnerDailySchedule decides the due slot and the target day |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 11048: configureRecapClock runs the minute loop and checkDailyRecap |
| `native/muesli-native/sources/muesli-native-app/time-turner-todos-view.swift` | Handler | line 167: RecapScheduleSettings presents the schedule controls |
| `native/muesli-native/sources/muesli-native-app/time-turner-recap-view.swift` | Handler | TimeTurnerRecapView hosts the "Daily recap settings" popover |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | declares the "Automatic recap" choices and the "Generate at" menu |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2477: recapSchedule stores the schedule mode |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/time-turner-recap-source-tests.swift` | Automated test | Checks local day targeting, slot stability and retry backoff |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/recap-schedule.md`
- Origin: upstream

Related references:
- [time-turner-recaps.md](time-turner-recaps.md) - Daily recaps
- [time-turner-settings.md](time-turner-settings.md) - Time Turner settings
