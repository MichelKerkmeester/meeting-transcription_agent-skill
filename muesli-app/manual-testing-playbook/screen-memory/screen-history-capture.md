---
title: "MUE-155 -- Screen history capture"
description: "This scenario checks Screen history capture for MUE-155: a change on screen in a TextEdit window is saved with its recognized text and a search for the word Velmoor finds that capture again."
version: 1.0.0.0
---

# MUE-155 -- Screen history capture

---

## 1. OVERVIEW

This scenario checks that Time Turner saves a capture of the window in front with its recognized text and that the search in the **History** tab finds that text again. Saved screen history is what a later search and a daily recap work from.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Time Turner is on. It needs Screen Recording and Accessibility, both granted to Muesli.
- TextEdit is not in the **Excluded apps** list.
- Screen history is running, not paused, and no meeting is recording, because either state stops capture.

- Feature ID: MUE-155
- Feature Name: Screen history capture
- Scenario Objective: A window with the word Velmoor in it is captured within one interval and a search for that word returns the capture.
- Exact Prompt: `I want to see what my screen looked like a few minutes ago and find the word Velmoor in it.`

### Exact Command Sequence

1. Click **Time Turner** in the sidebar.
2. Click the gear button beside the capture status. Its help text reads **Time Turner settings**.
3. Note the value shown next to **Check screen every**, then set it to `2 seconds`.
4. Click **Done**.
5. Open TextEdit, write `Velmoor lanterns` in a new document and leave that window in front for about ten seconds.
6. Switch back to Muesli. The **History** tab of **Time Turner** shows today.
7. Click the magnifier button just left of the **On this Mac** label.
8. Type `Velmoor` in the field **Search captured text or window titles**.

### Expected Signals

- Step 3: the **Check screen every** popup shows `2 seconds`.
- Step 6: the day track shows at least one capture taken while TextEdit was in front, with the TextEdit icon above the track.
- Step 7: a popover titled **Search screen history** opens.
- Step 8: a result row names TextEdit, shows a capture time and shows a line of the captured text with `Velmoor` in it.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the TextEdit window has a capture in today's history after the wait and the search for `Velmoor` lists that capture.
- FAIL when no capture of the TextEdit window appears after more than one interval or when the search reports **No matching captures** for a window that held the word in front of the screen.

### Failure Triage

1. Read the capture status on the **Time Turner** page and check that it does not name a missing permission.
2. Open the **Excluded apps** section and check that TextEdit is not listed there.
3. Run `muesli-cli time-turner search --query Velmoor` and check whether the capture is present outside the window.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Screen Recording or Accessibility is not granted, so no capture is ever made.
- Undo: set **Check screen every** back to the value noted in step 3, then close the TextEdit document without saving. Captures made for this run stay until storage retention removes them.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/screen-history-capture.md`](../../feature-catalog/screen-memory/screen-history-capture.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-155
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/screen-history-capture.md`
