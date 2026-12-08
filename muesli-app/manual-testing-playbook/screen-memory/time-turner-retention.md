---
title: "MUE-154 -- Screenshot retention"
description: "This scenario checks Screenshot retention for MUE-154: the two retention limits, the confirmation before a lower limit and the history that survives it"
version: 1.0.0.0
---

# MUE-154 -- Screenshot retention

---

## 1. OVERVIEW

This scenario checks the two limits that decide when screenshots and searchable text expire and the confirmation that guards a lower limit. The app runs the cleanup on its own while it is open. Days past a limit need older history to see, so this run checks the prompt, the new value and that today's captures stay.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Time Turner is on. In Settings the **Screen history** row shows its switch on.
- Screen Recording and Accessibility are granted to muesli.
- Today holds at least one capture.
- No capture on this Mac is older than `7 days`, so the lower limit removes nothing. This run can delete older captures for good, so record `SKIP` when you are not sure.
- The **Keep searchable history for** setting is above its shortest value, so a lower choice exists.

- Feature ID: MUE-154
- Feature Name: Screenshot retention
- Scenario Objective: A lower history limit asks for confirmation, shows the new value and leaves today's captures in place.
- Exact Prompt: `I want to shorten how long my searchable screen history is kept and see that today's screenshots stay.`

### Exact Command Sequence

1. Open Muesli and click **Time Turner** in the sidebar.
2. Click the **History** tab.
3. Click the gear button whose help text reads **Time Turner settings**.
4. Note the value shown by the **Keep searchable history for** menu.
5. Open that menu and choose the `7 days` option.
6. Read the alert and click **Change and Allow Deletion**.
7. Click **Done**.

### Expected Signals

- Step 1: a page titled **Time Turner** opens.
- Step 2: the panel shows today's screenshot and the scrub track below it.
- Step 3: a sheet titled **Time Turner** opens.
- Step 4: the **Storage & retention** group shows **Keep searchable history for** with a value such as `30 days`.
- Step 5: an alert titled **Change history limits?** opens with **Keep Current Settings** and **Change and Allow Deletion** and the row keeps its old value.
- Step 6: the alert closes and the row shows `7 days`.
- Step 7: the sheet closes and the History view behind it still shows today's captures.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a lower history limit asks for confirmation, the new value shows after it and today's captures are still listed
- FAIL when the limit changes with no confirmation, the row keeps the old value after confirmation or today's captures disappear from **History** after the change

### Failure Triage

1. Open the menu again, check the saved value and check that `Until I delete it` asks for no alert.
2. Open **How retention works** in the same group and read the note about shorter limits.
3. Quit and reopen Muesli and check the **History** tab still lists today's captures.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the history limit is already at `7 days`, so no lower choice exists to confirm.
- Undo: Open the gear again and set **Keep searchable history for** back to the value noted in step 4. A longer limit asks for no confirmation.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/time-turner-retention.md`](../../feature-catalog/screen-memory/time-turner-retention.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-154
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/time-turner-retention.md`
