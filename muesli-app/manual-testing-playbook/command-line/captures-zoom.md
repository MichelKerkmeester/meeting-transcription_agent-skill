---
title: "MUE-199 -- Render a capture span"
description: "This scenario checks Render a capture span for MUE-199: a short span of one saved capture renders into new frames and a contact sheet, once around a timestamp and once around a numbered mark."
version: 1.0.0.0
---

# MUE-199 -- Render a capture span

---

## 1. OVERVIEW

This scenario checks that a bounded span of one saved Vidshot capture renders into new images, first around a timestamp and then around a mark made during recording.
It also checks that the command refuses a call that names no span, so a caller learns the selector rule before rendering anything.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is open.
- **Enable Vidshot** is on under **Experimental**.
- Muesli holds the Screen Recording, Microphone, Accessibility and Input Monitoring permissions.
- **Draw modifier** under **Experimental** is Shift.
- A TextEdit window with an empty document is open behind Muesli.

- Feature ID: MUE-199
- Feature Name: Render a capture span
- Scenario Objective: Both selectors render frames with a span and a contact sheet. A call with no selector is refused before anything renders.
- Exact Prompt: `I want to pull a few seconds out of a Vidshot capture as images, once around a time I choose and once around a mark I made.`

### Exact Command Sequence

1. Click **Vidshots** in the sidebar and click **Start Vidshot**.
2. Click the TextEdit window to choose it as the capture target.
3. Wait about two seconds, then hold Shift and click once inside the window without moving the pointer.
4. Wait about six more seconds, then click **Finish** in the floating indicator.
5. Wait until the floating indicator stops showing **Processing**.
6. Run `muesli-cli captures zoom latest --at 0:03`.
7. Run `muesli-cli captures zoom latest --mark 1`.
8. Run `muesli-cli captures zoom latest` with no selector.

### Expected Signals

- Step 3: a red ring with a number flashes at the pointer and fades.
- Step 5: the indicator stops showing **Processing** and shows a result word, for example **Ready** or **Copied**.
- Step 6: the JSON shows `ok` as `true`, a `t0`, a `t1` larger than `t0`, a `contactSheet` path and at least one entry in `frames`.
- Step 7: the JSON shows the same fields and a `contactSheet` path that differs from the one in step 6.
- Step 8: the command exits with status 4 and an error code of `invalid_input`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when both selector runs exit with status 0 and each prints a contact sheet path and at least one frame. The call with no selector is refused.
- FAIL when a selector run exits with a non-zero status or no frames are written or the call with no selector is accepted

### Failure Triage

1. Run `muesli-cli captures get latest --manifest` and check that the `marks` list holds an entry with an `id` of `m1`.
2. Open **Vidshots** and open the capture. Its marks list should show `pin 1`.
3. Check **Draw modifier** under **Experimental** and repeat step 3 with that modifier.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Input Monitoring permission is missing, so the pin is never recorded.
- Undo: Hover the capture row in **Vidshots** and click the button whose help text reads **Delete Vidshot**, then confirm **Delete Vidshot** in the dialog. The zoom images go with it.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/captures-zoom.md`](../../feature-catalog/command-line/captures-zoom.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-199
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/captures-zoom.md`
