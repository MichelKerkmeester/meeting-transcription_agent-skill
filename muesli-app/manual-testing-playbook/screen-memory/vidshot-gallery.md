---
title: "MUE-157 -- Vidshot gallery"
description: "This scenario checks Vidshot gallery for MUE-157: a finished capture opens from the Vidshots list with its video, its narration transcript and its copy actions."
version: 1.0.0.0
---

# MUE-157 -- Vidshot gallery

---

## 1. OVERVIEW

This scenario checks the Vidshots list and the detail view of a finished capture: the title, the date, the duration, the narration text and the copy buttons. The detail view is where a capture is read before it is shared.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Vidshot is on, with **Enable Vidshot** switched on in the **Vidshot** section of the **Experimental** pane in **Settings**.
- Screen Recording, Microphone, Accessibility and Input Monitoring are granted to Muesli, because a capture has to exist before it can be opened.
- An on-device speech model is downloaded, so that the narration of the capture is transcribed. Without one a capture shows a **No transcript** line.
- The **Vidshots** list holds at least one finished capture, recorded in this run or an earlier one.

- Feature ID: MUE-157
- Feature Name: Vidshot gallery
- Scenario Objective: A saved capture opens from the list with its video, its narration transcript and a working copy action.
- Exact Prompt: `I want to open one of my saved screen recordings and read what I said over it.`

### Exact Command Sequence

1. Click **Vidshots** in the sidebar.
2. Click the title **Vidshot** on the first row.
3. Read the title, the date and the duration on the line above the player.
4. Read the text under the heading **Narration**.
5. Click **Context**.
6. Click **Vidshots** at the top left to return to the list.

### Expected Signals

- Step 1: the rows are grouped by day and each row shows the recording time, then **Vidshot**, the recorded app name and a duration.
- Step 2: the detail shows a player with the recording and the buttons **Context**, **Image**, **Video** and **Video + context files**.
- Step 4: the narration text holds the words that were spoken during the capture.
- Step 5: **Copied** appears under those buttons.
- Step 6: the list returns with the same row still in place.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the saved capture opens with its video, its narration transcript and the copy buttons and **Context** reports **Copied**.
- FAIL when the detail reports **Media unavailable** or **No transcript saved** for a finished capture. Also FAIL when the copy reports **Copy failed**.

### Failure Triage

1. Read the state line under the player. **Processing** means the capture has not finished.
2. Check that words were spoken during the recording, because a silent capture has no transcript.
3. Quit and reopen Muesli, then open **Vidshots** again and check whether the row still opens.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Vidshots list is empty, so there is no saved capture to open.
- Undo: Nothing to undo. The clipboard holds the capture context after step 5.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/vidshot-gallery.md`](../../feature-catalog/screen-memory/vidshot-gallery.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-157
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/vidshot-gallery.md`
