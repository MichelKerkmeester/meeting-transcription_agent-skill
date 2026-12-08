---
title: "MUE-153 -- Time Turner settings"
description: "This scenario checks Time Turner settings for MUE-153: the capture, exclusion and storage rows of the settings sheet and a switch that survives reopening"
version: 1.0.0.0
---

# MUE-153 -- Time Turner settings

---

## 1. OVERVIEW

This scenario checks the Time Turner settings sheet, its capture, exclusion and storage rows and the switch that saves a change. The same section is the only place where capture is turned on or off. A switch that does not survive reopening hides a save failure.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- The **Pause on inactivity** switch is on, which is the default.
- Muesli is installed and open.
- Time Turner is on. In Settings the **Screen history** row shows its switch on.
- Screen Recording and Accessibility are granted to muesli, so no **Capture needs permission** row appears.

- Feature ID: MUE-153
- Feature Name: Time Turner settings
- Scenario Objective: The gear opens a sheet with the capture, exclusion and storage rows and a changed switch stays changed after the sheet is reopened.
- Exact Prompt: `I want to look at the screen history settings and turn off the pause while I am away.`

### Exact Command Sequence

1. Open Muesli and click **Time Turner** in the sidebar.
2. Click the gear button whose help text reads **Time Turner settings**.
3. Note the position of the **Pause on inactivity** switch.
4. Click that switch to turn it off.
5. Click **Done**.
6. Click the gear button again.
7. Click the **Pause on inactivity** switch to turn it back on.

### Expected Signals

- Step 1: a page titled **Time Turner** opens with a gear button at its top right.
- Step 2: a sheet titled **Time Turner** opens with **Open in Settings** and **Done** at the top.
- Step 3: the sheet lists **Screen history**, the **Capture** group with **Pause on inactivity** and **Check screen every**, the **Excluded apps** group with **Add app…** and the **Storage & retention** group with **Keep screenshots for**, **Keep searchable history for**, **Screenshot storage budget**, **Screenshot storage**, **Available disk space** and **How retention works**.
- Step 4: the switch moves to the off position.
- Step 5: the sheet closes and the Time Turner page shows again.
- Step 6: the sheet opens again on the same rows.
- Step 7: the switch is still off and moves back to on after the click.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the sheet shows the capture, exclusion and storage rows, the changed switch is still off after the sheet is reopened and the switch then returns to on
- FAIL when a named row is missing, the switch returns to on after the sheet is closed and reopened or **Done** leaves the sheet open

### Failure Triage

1. Check the **Experimental** pane in Settings shows the same **Time Turner** section and the same switch.
2. Check that Screen Recording and Accessibility are granted, then reopen the sheet.
3. Quit and reopen Muesli after step 4 and check the **Pause on inactivity** switch is still off.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Time Turner is off, so the sheet shows the **Screen history** row with **Set up…** and none of the other rows.
- Undo: Step 7 turns **Pause on inactivity** back on, which is the default.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/time-turner-settings.md`](../../feature-catalog/screen-memory/time-turner-settings.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-153
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/time-turner-settings.md`
