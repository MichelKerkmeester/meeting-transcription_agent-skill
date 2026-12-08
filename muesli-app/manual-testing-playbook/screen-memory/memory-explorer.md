---
title: "MUE-150 -- Memory explorer"
description: "This scenario checks Memory explorer for MUE-150: the scrub track, the moment buttons and the captured text panel"
version: 1.0.0.0
---

# MUE-150 -- Memory explorer

---

## 1. OVERVIEW

This scenario checks the screen history of one day, the track that scrubs through it and the panel that shows the text saved with a screenshot. It also checks that the explorer opens in its own window. Scrubbing is the only way to reach an earlier moment of a long day.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Time Turner is on. In Settings the **Screen history** row shows its switch on.
- Screen Recording and Accessibility are granted to muesli.
- Today holds at least three captures from two different apps. Working in two apps for a minute with Time Turner on creates them.

- Feature ID: MUE-150
- Feature Name: Memory explorer
- Scenario Objective: Dragging the track and the moment buttons change the shown screenshot and the expanded window lists the text captured with it.
- Exact Prompt: `I want to move through the screenshots of today and read the text that was captured with one of them.`

### Exact Command Sequence

1. Open Muesli and click **Time Turner** in the sidebar.
2. Click **History**.
3. Drag on the scrub track under the screenshot from its right end to its left end.
4. Click the right chevron in the track row, labelled **Next moment**.
5. Click the left chevron in the track row, labelled **Previous moment**.
6. Click the arrow button at the top right of the panel, labelled **Expand screen history**.
7. Click the text button at the bottom of the screenshot, whose help text reads **Show captured text**.
8. Click the x button at the top right of the **Captured text** panel.

### Expected Signals

- Step 1: a page titled **Time Turner** opens.
- Step 2: the panel under the tabs shows a screenshot of the chosen day, the app name at its top left, the **On this Mac** label at its top right and the scrub track below. It may not be the newest one, so click the right end of the track to select the newest moment.
- Step 3: the clock time above the track moves earlier and an earlier screenshot replaces the one shown.
- Step 4: the counter beside the arrows rises by one and a later screenshot shows.
- Step 5: the counter drops back by one and the earlier screenshot returns.
- Step 6: a window covers the screen with the title **Time Turner**, a button labelled **Close screen history** at its top right, its own day chevrons and the same **On this Mac** label.
- Step 7: a **Captured text** panel opens beside the screenshot with the words saved at that moment, or **No readable text in this moment.** when none were saved.
- Step 8: the panel closes and the screenshot fills the row again.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the track and the moment buttons change the shown screenshot, the explorer opens in its own window and the **Captured text** panel lists the text of the selected moment
- FAIL when dragging leaves the screenshot unchanged, a moment button skips more than one capture, the window does not open or the **Captured text** panel stays empty while the screenshot shows readable text

### Failure Triage

1. Check the date button shows today and the track holds more than one bar.
2. Check in Time Turner settings that the app in the screenshot is not under **Excluded apps**.
3. Quit and reopen Muesli, return to **History** and check the track still lists the same captures.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example today holds fewer than two captures, so the track has nothing to scrub.
- Undo: close the screen history window with **Close screen history**, then click the newest moment on the track if the page is left on an older one.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/memory-explorer.md`](../../feature-catalog/screen-memory/memory-explorer.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-150
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/memory-explorer.md`
