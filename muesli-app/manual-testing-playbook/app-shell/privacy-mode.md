---
title: "MUE-222 -- Privacy mode"
description: "This scenario checks Privacy mode for MUE-222: the Timeline switch shows its notice, pauses Time Turner and survives a page change."
version: 1.0.0.0
---

# MUE-222 -- Privacy mode

---

## 1. OVERVIEW

This scenario checks that the **Privacy** switch in the Timeline header turns on the notice about saved activity and pauses Time Turner. Dictations and other captured activity are refused while the switch is on, so the visible effects are the notice and the paused status.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- The **Privacy** switch in the Timeline header is off.

- Feature ID: MUE-222
- Feature Name: Privacy mode
- Scenario Objective: Confirm that the **Privacy** switch shows the notice about saved activity and pauses Time Turner.
- Exact Prompt: `I want to turn on privacy mode and see what it says it will save.`

### Exact Command Sequence

1. Click **Timeline** in the sidebar.
2. Find the **Privacy** label in the header and note the position of its switch.
3. Turn the switch on.
4. Click **Time Turner** in the sidebar.
5. Click **Timeline** in the sidebar.
6. Turn the **Privacy** switch off.

### Expected Signals

- Step 2: the header shows **Privacy** with a switch in the off position.
- Step 3: the switch moves to the on position and a line appears under the header reading **Of new activity on this Mac, only meetings and their recordings are saved. Time Turner and Cotypist are paused.**
- Step 4: the status beside the **Time Turner** heading names privacy mode as the reason capture is paused.
- Step 5: the switch is still on and the line about saved activity is still shown.
- Step 6: the switch moves to the off position and the line disappears.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the notice and the paused Time Turner status appear while the switch is on, survive a page change and clear when it is off.
- FAIL when the notice never appears or Time Turner still reports capture running or the switch returns to off after leaving the page.

### Failure Triage

1. Click **Timeline** again and check the header, because the notice is drawn only from the saved switch state.
2. Check the **Time Turner** status again after a few seconds, since it is refreshed when the page opens.
3. Turn the switch off and on again and compare the two pages.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Privacy switch is missing from the Timeline header.
- Undo: Step 6 turns **Privacy** off again. Nothing else changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/privacy-mode.md`](../../feature-catalog/app-shell/privacy-mode.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-222
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/privacy-mode.md`
