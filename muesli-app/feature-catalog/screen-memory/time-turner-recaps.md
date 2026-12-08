---
title: "Daily recaps"
description: "Daily recaps write a summary of a day from the screen history and from the other sources the user turns on."
trigger_phrases:
  - "daily recaps"
  - "time turner recap"
  - "generate recap"
  - "recap sources"
version: 1.0.0.0
---

# Daily recaps

## 1. OVERVIEW

Daily recaps write a summary of a day from the screen history and from the other sources the user turns on.

A user reads the recap on the "Recap" tab of Time Turner and copies it when needed.

---

## 2. HOW IT WORKS

The "Recap" tab mounts `TimeTurnerRecapView` for the chosen day. The view loads a saved recap through `TimeTurnerRecapModel`. It shows a "Generate" button while no recap exists, and an "Update" button when the provider, the model or the sources differ from those of the loaded recap. Generation waits until `TimeTurnerRecapAvailability` reports ready, and that check adds `warmup`, which `TimeTurnerRecapAvailability` sets to 12 * 60 * 60 seconds, after capture became ready.

Insights appear under section headings. Each insight carries a button per source: a capture opens in the explorer, a history item opens a preview sheet and a meeting opens in Chat.

The "Copy summary" button copies the prose without screenshot references or model details. Once a recap exists, a menu holds "Check for updates", "Generate again…" and, with more than one version, "Versions". The gear button opens "Recap settings" with the backend, the model once a recap backend of its own is chosen, "Automatic recap" and, while the schedule is on, "Generate at". The "Recap sources" button opens "Skill sources", where Time Turner is always included and each other source class has a toggle taken from `TimeTurnerRecapInput`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/time-turner-recap-view.swift` | Handler | line 11: TimeTurnerRecapView draws the recap, its source buttons and its actions |
| `native/muesli-native/sources/muesli-native-app/time-turner-recap.swift` | Shared | line 66: TimeTurnerRecapAvailability decides whether a day can be recapped |
| `native/muesli-native/sources/muesli-native-app/time-turner-recap.swift` | Shared | line 225: TimeTurnerRecapModel loads, generates and revalidates a saved recap |
| `native/muesli-native/sources/muesli-native-app/time-turner-recap-inputs.swift` | Shared | line 9: TimeTurnerRecapInput names the source classes a recap may include |
| `native/muesli-native/sources/muesli-native-app/time-turner-recap-store.swift` | Shared | line 10: SavedTimeTurnerRecap is the recap record written to the local database |
| `native/muesli-native/sources/muesli-native-app/time-turner-todos-view.swift` | Handler | line 167: RecapScheduleSettings holds the backend, the model and the schedule controls |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/time-turner-recap-tests.swift` | Automated test | Checks `TimeTurnerRecapAvailability`, `TimeTurnerRecap` and `SavedTimeTurnerRecap` behavior |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/time-turner-recaps.md`
- Origin: upstream

Related references:
- [recap-schedule.md](recap-schedule.md) - Runs a recap on a schedule
- [time-turner-todos.md](time-turner-todos.md) - The follow-ups a recap produces
