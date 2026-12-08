---
title: "MUE-197 -- Get a Vidshot capture"
description: "This scenario checks Get a Vidshot capture for MUE-197: the saved summary, the artifact paths that exist and the recorded failures come back for one capture and the manifest appears only when it is asked for."
version: 1.0.0.0
---

# MUE-197 -- Get a Vidshot capture

---

## 1. OVERVIEW

This scenario checks that one saved Vidshot capture can be read back from the command line with its summary, its available artifact paths and its failures.
It also checks that the validated manifest appears only when the flag asks for it, so a caller learns what it may open next.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is open.
- Vidshot is on. If **Enable Vidshot** is off under **Experimental**, turn it on and note that it was off.
- Muesli holds the Screen Recording, Microphone, Accessibility and Input Monitoring permissions.
- A TextEdit window with an empty document is open behind Muesli.

- Feature ID: MUE-197
- Feature Name: Get a Vidshot capture
- Scenario Objective: One saved capture is read twice, once without the manifest and once with it. Both payloads carry the saved summary and the available paths.
- Exact Prompt: `I want to read back the summary and the saved file paths of one Vidshot capture from the command line.`

### Exact Command Sequence

1. Click **Vidshots** in the sidebar and click **Start Vidshot**.
2. Click the TextEdit window to choose it as the capture target.
3. Wait about ten seconds, then click **Finish** in the floating indicator.
4. Wait until the floating indicator stops showing **Processing**.
5. Run `muesli-cli captures get latest`.
6. Run `muesli-cli captures get latest --manifest`.

### Expected Signals

- Step 1: the screen dims and a hint bar sits near the top of the display.
- Step 2: a red outline frames the TextEdit window and the floating indicator shows a running timer.
- Step 3: the floating indicator shows **Processing**.
- Step 4: the indicator stops showing **Processing** and shows a result word, for example **Ready** or **Copied**.
- Step 5: the JSON shows `ok` as `true`, a `state` of `ready`, a `summary` that starts with `Vidshot` and a `paths` object with a `summary` path. It has no top-level `manifest` object. A `manifest` path inside `paths` is present in both runs.
- Step 6: the same JSON adds a `manifest` object with `keyframes` and `marks` lists.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when both runs exit with status 0, the first JSON carries a `summary` and a `paths` object with a `summary` path and no top-level `manifest` object and the second JSON adds that object
- FAIL when either run exits with a non-zero status or a top-level `manifest` object is present in the run without the flag or missing from the run with it

### Failure Triage

1. Run `muesli-cli captures list --limit 1` and check that the newest capture is the one you just made.
2. Open **Vidshots** and open the capture. Check that **Frames and timestamps** lists frames.
3. Check that the command reads the same Muesli install you recorded with. A dev lane needs `--support-dir`.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Screen Recording permission is missing and the capture never starts.
- Undo: Hover the capture row in **Vidshots** and click the button whose help text reads **Delete Vidshot**, then confirm **Delete Vidshot** in the dialog. Then turn **Enable Vidshot** off if it was off before.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/captures-get.md`](../../feature-catalog/command-line/captures-get.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-197
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/captures-get.md`
