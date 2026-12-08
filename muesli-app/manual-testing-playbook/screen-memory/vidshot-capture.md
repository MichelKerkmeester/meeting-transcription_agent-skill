---
title: "MUE-156 -- Vidshot capture"
description: "This scenario checks Vidshot capture for MUE-156: a chosen window is recorded with spoken narration and the finished capture lands in the Vidshots list with a ready notice."
version: 1.0.0.0
---

# MUE-156 -- Vidshot capture

---

## 1. OVERVIEW

This scenario checks that Vidshot records the window you pick, keeps your spoken narration and ends as a saved capture. That capture is what the gallery, the drawing overlay and the copy buttons work from.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Vidshot is on. In **Settings**, in the **Experimental** pane, the **Vidshot** section shows **Enable Vidshot** switched on.
- Screen Recording, Microphone, Accessibility and Input Monitoring are granted to Muesli.
- An on-device speech model is downloaded, since the spoken narration is transcribed on this Mac. Without one the card reads **Vidshot needs attention** on a correct build.
- No meeting, dictation, Quill or computer use task is running.
- A TextEdit window with the text `Lantern Orchard check-in` is open.

- Feature ID: MUE-156
- Feature Name: Vidshot capture
- Scenario Objective: A picked window records with narration and the finished capture shows up as a new Vidshot with a ready notice.
- Exact Prompt: `I want to record one window while I talk, then find the recording later.`

### Exact Command Sequence

1. Click **Vidshots** in the sidebar.
2. Click **Start Vidshot**.
3. On the dimmed screen, click the TextEdit window.
4. Read the first line of the fixture script aloud.
5. Click **Finish** in the floating capsule.
6. Wait for the card that is titled **Vidshot ready**.
7. Click **Open Vidshot** on that card.
8. Click **Vidshots** at the top left to return to the list.

### Expected Signals

- Step 2: the screen dims and a hint reads **Drag to select a region  ·  Click a window  ·  Esc to cancel**.
- Step 3: a floating capsule shows a red dot, a timer that counts up and a **Finish** button.
- Step 5: the capsule headline changes to **Processing**.
- Step 6: a card appears with the title **Vidshot ready** and a button **Open Vidshot**.
- Step 7: the capture opens with its title, its date, its duration and a **Narration** section holding the words you read.
- Step 8: the list holds a new row that shows **Vidshot**, the TextEdit app name and a duration.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the picked window records with narration and the finished capture opens from a new row in **Vidshots** after a **Vidshot ready** card.
- FAIL when the recording never starts after the window click. Also FAIL when the card is titled **Vidshot needs attention** or no new row appears in **Vidshots**.

### Failure Triage

1. Click **Open** on the capsule and read any line under the video that names a failed stage.
2. Check that Screen Recording, Microphone, Accessibility and Input Monitoring are on for the app you are actually running.
3. Check that no meeting, dictation, Quill or computer use task is still running, because each one blocks a Vidshot start.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example one of the four permissions is not granted, so the capture stops before recording starts.
- Undo: open the new capture in **Vidshots**, click **Delete…**, confirm **Delete capture** and close the TextEdit document without saving. If you switched **Enable Vidshot** on for this run, switch it off again.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/vidshot-capture.md`](../../feature-catalog/screen-memory/vidshot-capture.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-156
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/vidshot-capture.md`
