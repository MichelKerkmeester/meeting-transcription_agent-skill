---
title: "MUE-045 -- Choose the screen to record"
description: "This scenario checks Choose the screen to record for MUE-045: a screen recording starts only after you pick a window or a display in the confirmation sheet."
version: 1.0.0.0
---

# MUE-045 -- Choose the screen to record

---

## 1. OVERVIEW

This scenario checks the confirmation sheet that stands between a recording meeting and a screen recording. It matters because no screen is captured until you pick a window or a display and confirm. The recorded clip is then saved with the meeting.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in Settings.
- Microphone access is granted to muesli in System Settings.
- Screen Recording access is granted to muesli in System Settings.
- A Finder window is open on screen, so the picker has a window from another app to list.
- At least 2 GB of disk space is free, which a screen recording requires.
- No meeting is recording.

- Feature ID: MUE-045
- Feature Name: Choose the screen to record
- Scenario Objective: A screen recording of a chosen window starts only after the source is picked in the confirmation sheet.
- Exact Prompt: `I want to record a window in my meeting and see that nothing is captured until I confirm the window.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Hover the round button at the bottom right until **Quick Note** shows, then click it.
3. Wait for the running timer in the meeting header.
4. Click **Details**.
5. Click **Record Screen…** in the popover.
6. In the sheet titled **Record meeting screen**, check that **Record Screen** is disabled and click the card of the Finder window.
7. Click **Record Screen**.
8. Read the fixture script aloud at a normal pace.
9. Click **Stop**.

### Expected Signals

- Step 2: a new meeting opens.
- Step 3: the meeting header shows a red dot beside a running timer.
- Step 5: a sheet titled **Record meeting screen** appears over the meeting window.
- Step 6: **Record Screen** is greyed out until the card is clicked, and the clicked card gets a highlighted border.
- Step 7: the sheet closes and the meeting header shows **Recording screen** with the window name.
- Step 8: the header keeps showing **Recording screen** while you read.
- Step 9: the status shows **Processing**, and a screen clip player appears under the meeting title.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the sheet lists a window, **Record Screen** becomes enabled only after a card is picked and the meeting shows **Recording screen** and a saved clip after **Stop**.
- FAIL when no sheet appears, no source is listed, **Record Screen** never becomes enabled or the meeting shows no screen clip after the stop.

### Failure Triage

1. Check the Screen Recording permission for muesli in System Settings.
2. Check that the meeting header showed the running timer before you clicked **Details**.
3. Open the sheet again, click **Entire displays** and check that a display card is listed.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Screen Recording permission is not granted to muesli.
- Undo: once the meeting shows **Completed**, open the fixture meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/screen-source-picker.md`](../../feature-catalog/meeting-recording/screen-source-picker.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-045
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/screen-source-picker.md`
