---
title: "Recap to-dos"
description: "Recap to-dos collect the follow-up actions saved from recaps and let the user complete, snooze or delete them."
trigger_phrases:
  - "recap to-dos"
  - "time turner to-dos"
  - "follow-ups from recaps"
  - "snooze a to-do"
version: 1.0.0.0
---

# Recap to-dos

## 1. OVERVIEW

Recap to-dos collect the follow-up actions saved from recaps and let the user complete, snooze or delete them.

A user opens them on the "To-dos" tab of Time Turner, or from "View to-dos" beside the follow-ups of a recap.

---

## 2. HOW IT WORKS

The tab shows "Open to-dos" with the newest first. `TimeTurnerTodosView` reads the rows through the `todos` query of `TimeTurnerRecapStore` on a background task and reads again when `timeTurnerTodosChanged` fires and when the app becomes active. When nothing is open the view shows "No open to-dos. Follow-ups from saved recaps appear here."

The circle button completes or reopens a row through `setTodo`. The bell menu sets a repeating reminder with "Every 12 hours", "Every 24 hours" and "Off" through `snoozeTodo`. `checkTodoReminders` raises a "To-do reminder" notification with the action "View to-do" when a reminder comes due.

A follow-up becomes a to-do when the recap is saved, and `TimeTurnerTaskReconciliation` asks the model which existing task the action matches so a repeated action keeps one identity. "View supporting recap" reopens the recap that produced the row through `openTimeTurnerRecap`. The trash button asks "Delete to-do?" and states that the to-do and its reminders go while the recap stays.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/time-turner-todos-view.swift` | Handler | line 7: TimeTurnerTodosView lists the open and completed to-dos with their actions |
| `native/muesli-native/sources/muesli-native-app/time-turner-recap-store.swift` | Shared | line 336: Todo holds one to-do with its recap key and reminder fields |
| `native/muesli-native/sources/muesli-native-app/time-turner-recap-store.swift` | Shared | line 65: TimeTurnerRecapStore reads and writes the to-do rows |
| `native/muesli-native/sources/muesli-native-app/time-turner-task-reconciliation.swift` | Shared | line 10: TimeTurnerTaskReconciliation matches a follow-up to an existing task |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 369: timeTurnerFocusedTodo marks the to-do the current navigation highlights |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 11146: checkTodoReminders posts the reminder when one comes due |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/time-turner-recap-source-tests.swift` | Automated test | Exercises `TimeTurnerRecapStore` to-dos across days, completion and reminders |

---

## 4. SOURCE METADATA

- Group: Screen memory
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `screen-memory/time-turner-todos.md`
- Origin: upstream

Related references:
- [time-turner-recaps.md](time-turner-recaps.md) - The recap that produces the follow-ups
- [recap-schedule.md](recap-schedule.md) - Runs a recap on a schedule
