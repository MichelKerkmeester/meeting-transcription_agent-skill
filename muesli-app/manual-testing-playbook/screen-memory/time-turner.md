---
title: "MUE-149 -- Time Turner screen history"
description: "This scenario checks Time Turner screen history for MUE-149: the page, its three tabs, the day strip and the pause button"
version: 1.0.0.0
---

# MUE-149 -- Time Turner screen history

---

## 1. OVERVIEW

This scenario checks the Time Turner page, its three tabs and the day strip that moves one day at a time. It also checks that the pause button stops and restarts screen history. These controls sit above every history view, so a broken tab or a broken day strip hides the whole feature.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Time Turner is on. In Settings the **Screen history** row shows its switch on.
- Screen Recording and Accessibility are granted to muesli.
- Time Turner was started before today, so an earlier day exists.
- No meeting or dictation recording is running.

- Feature ID: MUE-149
- Feature Name: Time Turner screen history
- Scenario Objective: Each tab switches its pane and the day strip moves one day at a time, with the pause button swapping to resume and back.
- Exact Prompt: `I want to open my screen history, look at yesterday and then pause and resume it.`

### Exact Command Sequence

1. Open Muesli and click **Time Turner** in the sidebar.
2. Click the **To-dos** tab.
3. Click the **History** tab.
4. Click the left chevron, labelled **Previous day**.
5. Click the right chevron, labelled **Next day**.
6. Click **Pause**.
7. Click **Resume**.

### Expected Signals

- Step 1: a page titled **Time Turner** opens with the tabs **History**, **Recap** and **To-dos**, a date button between two chevrons, a line of capture status text and a gear button whose help text reads **Time Turner settings**.
- Step 2: the **Open to-dos** heading shows and the date button and its two chevrons are gone.
- Step 3: the day strip returns, the date button still shows today and the right chevron is greyed out.
- Step 4: the date on the middle button moves to the day before and the right chevron becomes available.
- Step 5: the date returns to today and the right chevron is greyed out again.
- Step 6: the button now reads **Resume** and the status line reads **Paused**.
- Step 7: the button reads **Pause** again and the status line no longer reads **Paused**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when each tab switches its pane, the day strip leaves the **To-dos** tab, the day buttons stop at today and **Pause** swaps with **Resume**
- FAIL when a tab shows the wrong pane, the day strip stays on **To-dos**, the right chevron stays available on today or the pause button does not change the status line

### Failure Triage

1. Check the sidebar is not collapsed, then click **Time Turner** again.
2. Quit and reopen Muesli and check the three tabs still switch and the day strip still hides on **To-dos**.
3. Check in Settings under **Experimental** that the **Screen history** switch is on and that both permissions are granted.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Time Turner was turned on today, so the left chevron is greyed out and no earlier day exists.
- Undo: Nothing to undo. Step 7 resumes screen history and no setting was changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/time-turner.md`](../../feature-catalog/screen-memory/time-turner.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-149
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/time-turner.md`
