---
title: "MUE-159 -- Scheduled recaps"
description: "This scenario checks Scheduled recaps for MUE-159: the automatic recap schedule keeps the chosen day and hour and hides the hour until a mode is picked."
version: 1.0.0.0
---

# MUE-159 -- Scheduled recaps

---

## 1. OVERVIEW

This scenario checks the controls that decide when Time Turner writes a daily recap: the mode, the hour and the note that says when the first recap becomes possible. It also checks that the choice survives closing and reopening the settings. The **Daily recap ready** card needs more than twelve hours of stored history, so this run checks the schedule and the blocker names that limit.

---

## 2. SCENARIO CONTRACT

Needs: permission, network-backend

Preconditions:
- Muesli is installed and open.
- Time Turner is on, with Screen Recording and Accessibility granted to Muesli.
- A recap text model backend is chosen and reachable, so a recap can be written at all.

- Feature ID: MUE-159
- Feature Name: Scheduled recaps
- Scenario Objective: The automatic recap mode and hour stay as chosen after the settings are reopened and the hour row follows the mode.
- Exact Prompt: `I want a daily recap written for me at a fixed hour without asking for it.`

### Exact Command Sequence

1. Click **Time Turner** in the sidebar.
2. Click the **Recap** tab.
3. Click the gear button at the right of the recap heading. Its tooltip reads **Model and automatic recap schedule**.
4. Note the values shown in **Automatic recap** and, if it is shown, in **Generate at**.
5. Choose **Off** in **Automatic recap**.
6. Choose **Current day** in **Automatic recap**.
7. Choose from **Generate at** the hour that matches the clock now.
8. Click outside the popover to close it.
9. Click the gear button again.

### Expected Signals

- Step 3: a popover titled **Recap settings** opens with the note **Runs while muesli is open. The notification opens your recap.**
- Step 5: the **Generate at** row is gone from the popover.
- Step 6: the **Generate at** row appears with `18:00`.
- Step 7: the hour in **Generate at** shows the hour you picked.
- Step 9: **Automatic recap** still shows **Current day** and **Generate at** still shows the hour picked in step 7.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Generate at** row hides for **Off**, shows `18:00` after **Current day** and the reopened settings keep that mode and the hour picked in step 7.
- FAIL when **Generate at** stays visible while **Automatic recap** reads **Off** or when the reopened settings show another mode or another hour.

### Failure Triage

1. Open the popover from the **Recap** tab, because the gear is absent on the **History** and **To-dos** tabs.
2. Check that Time Turner is on, because the schedule does nothing while screen history is off.
3. Read the message under the recap heading and check whether it names a missing permission or a backend.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Time Turner screen cannot be opened. Stored history does not block this run, since the schedule controls work without it.
- Undo: open the gear again, set **Automatic recap** back to the value noted in step 4 and set **Generate at** back to the hour it showed then.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/recap-schedule.md`](../../feature-catalog/screen-memory/recap-schedule.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-159
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/recap-schedule.md`
