---
title: "MUE-158 -- Draw on a capture"
description: "This scenario checks Draw on a capture for MUE-158: a line drawn over the recorded window while the Draw modifier is held is saved with the capture as a mark."
version: 1.0.0.0
---

# MUE-158 -- Draw on a capture

---

## 1. OVERVIEW

This scenario checks that holding the Draw modifier turns pointer movement into ink over the window a Vidshot records, that Command-Z removes the last line and that the saved capture keeps the mark. Marks are how a capture points at the exact spot being described.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Vidshot is on, with **Enable Vidshot** switched on in the **Vidshot** section of the **Experimental** pane in **Settings**.
- Screen Recording, Microphone, Accessibility and Input Monitoring are granted to Muesli.
- **Draw modifier** is set to Shift, which is the default.
- A TextEdit window with the text `Velmoor lanterns` is open.

- Feature ID: MUE-158
- Feature Name: Draw on a capture
- Scenario Objective: Ink follows the pointer over the recorded window, Command-Z removes the last line and the saved capture lists the mark.
- Exact Prompt: `I want to draw on the window while I record it and point at the spot I am describing.`

### Exact Command Sequence

1. Click **Vidshots** in the sidebar.
2. Click **Start Vidshot**.
3. On the dimmed screen, click the TextEdit window.
4. Hold Shift and drag a line across the window.
5. Release Shift and press Command-Z.
6. Hold Shift again and drag a second line across the window.
7. Click **Finish** in the floating capsule.
8. Open the first row in **Vidshots**.

### Expected Signals

- Step 3: a thin outline marks the edges of the recorded window.
- Step 4: a line follows the pointer over the window and fades away about a second after you release the key.
- Step 5: the line disappears from the window.
- Step 6: the second line shows in the same way and fades on its own.
- Step 8: below the player a line shows a pencil symbol and the marked area of the capture.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a line follows the pointer over the window while Shift is held, Command-Z clears the last line and the saved capture lists a mark for the line that was kept.
- FAIL when no line appears while Shift is held. Also FAIL when Command-Z leaves the line on screen or the saved capture lists no mark.

### Failure Triage

1. Read the **Draw modifier** row in **Settings** and draw with the key it names instead of Shift.
2. Press and release that key once before dragging, because the ink only arms after one release.
3. Check that the pointer stays inside the recorded window while you drag.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Input Monitoring is not granted, so no pointer events reach the ink layer.
- Undo: open the newest row in **Vidshots**, click **Delete…**, confirm **Delete capture** and close the TextEdit document without saving. **Draw modifier** is not changed by this run.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/vidshot-annotation.md`](../../feature-catalog/screen-memory/vidshot-annotation.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-158
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/vidshot-annotation.md`
