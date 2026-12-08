---
title: "MUE-198 -- Read capture frames"
description: "This scenario checks Read capture frames for MUE-198: the screenshots of one saved capture come back with their timestamps and full file paths that match the frame paths of the capture payload."
version: 1.0.0.0
---

# MUE-198 -- Read capture frames

---

## 1. OVERVIEW

This scenario checks that the frames of one saved Vidshot capture can be listed from the command line with a time and an absolute file path for each screenshot.
The same paths must agree with the paths of the capture payload, so a caller can pick a frame and open the image.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is open.
- **Enable Vidshot** is on under **Experimental**.
- Muesli holds the Screen Recording, Microphone, Accessibility and Input Monitoring permissions.
- A TextEdit window with an empty document is open behind Muesli.

- Feature ID: MUE-198
- Feature Name: Read capture frames
- Scenario Objective: The frame list of a finished capture carries timestamps and absolute paths that match the frame paths of the same capture in the capture payload.
- Exact Prompt: `I want to list the saved screenshots of one Vidshot capture so I can pick one and open it.`

### Exact Command Sequence

1. Click **Vidshots** in the sidebar and click **Start Vidshot**.
2. Click the TextEdit window to choose it as the capture target.
3. Wait about ten seconds, then click **Finish** in the floating indicator.
4. Wait until the floating indicator stops showing **Processing**.
5. Run `muesli-cli captures frames latest`.
6. Run `muesli-cli captures get latest`.

### Expected Signals

- Step 2: a red outline frames the TextEdit window and the floating indicator shows a running timer.
- Step 4: the indicator stops showing **Processing** and shows a result word, for example **Ready** or **Copied**.
- Step 5: the JSON shows `ok` as `true`, a `contactSheet` path and a `frames` list where each entry has an `index`, a `t` and a `file` path that ends in `.png`.
- Step 6: the `paths.frames` list of this JSON holds the same file paths in the same order.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the `frames` list is not empty, every listed file path ends in `.png` and each of those paths appears in the `paths.frames` list of the capture payload
- FAIL when the `frames` list is empty for a finished capture or no `contactSheet` path is reported or a listed `file` is not an absolute path or one of those paths is missing from `paths.frames`

### Failure Triage

1. Run `muesli-cli captures get latest` and read the `meta.warnings` list. A warning that names a frame means that image was dropped.
2. Open **Vidshots** and open the capture. Check that **Frames and timestamps** lists frames.
3. Record a longer capture, since a very short one yields a single frame.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no capture is saved because Screen Recording permission is missing.
- Undo: Hover the capture row in **Vidshots** and click the button whose help text reads **Delete Vidshot**, then confirm **Delete Vidshot** in the dialog.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/captures-frames.md`](../../feature-catalog/command-line/captures-frames.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-198
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/captures-frames.md`
