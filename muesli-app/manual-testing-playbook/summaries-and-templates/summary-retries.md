---
title: "MUE-101 -- Summary retries"
description: "This scenario checks Summary retries for MUE-101: the retry count stays inside its range, switches between retry and retries and survives a restart."
version: 1.0.0.0
---

# MUE-101 -- Summary retries

---

## 1. OVERVIEW

The retry count decides how often a failed meeting summary runs again before the error is reported. This scenario checks the number field, its range from 0 to 5 and the word that follows the number. A summary that retries does so quietly, so the retry loop itself is not part of this scenario and the field is what a person can see.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- The **Summary retries** field holds a number between `0` and `5` and that number is noted before step 3.

- Feature ID: MUE-101
- Feature Name: Summary retries
- Scenario Objective: The retry field stops at 0 and at 5, names its unit correctly and keeps its value after a restart.
- Exact Prompt: `I want to change how many times a failed meeting summary is tried again.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, then click **Meetings** in the row of settings sections.
2. Find the **Summary retries** row in **Meeting Notes** and note the number in the field and the word at its right.
3. Click the up arrow beside the field until the number stops rising.
4. Click the down arrow beside the field until the number stops falling.
5. Click the up arrow beside the field once.
6. Quit muesli, open it again, then open **Settings** and click **Meetings**.
7. Set the field back to the number noted in step 2.

### Expected Signals

- Step 2: the field holds a number between `0` and `5` and the word at its right is **retry** or **retries**.
- Step 3: the number stops at `5` and the word at its right reads **retries**.
- Step 4: the number stops at `0` and the word at its right reads **retries**.
- Step 5: the number reads `1` and the word at its right reads **retry**.
- Step 6: after the restart the field still reads `1` and the word still reads **retry**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the field stops at `5` and at `0`, it reads **retry** only at `1` and the value is still there after the restart
- FAIL when the number rises above `5` or falls below `0`, the word at its right does not follow the number, or the field shows another number after the restart

### Failure Triage

1. Press Return after a click in the field, then use the arrows again.
2. Switch to another settings pane and back, then look at the field again.
3. Quit muesli a second time and reopen it, then look at the field once more.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no way to quit and reopen muesli during the run.
- Undo: set the **Summary retries** field back to the number noted in step 2.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/summary-retries.md`](../../feature-catalog/summaries-and-templates/summary-retries.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-101
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/summary-retries.md`
