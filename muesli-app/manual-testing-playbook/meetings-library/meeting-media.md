---
title: "MUE-093 -- Meeting video playback"
description: "This scenario checks Meeting video playback for MUE-093: a screen capture recorded with a meeting pauses, resumes, stops and then plays back in the media area."
version: 1.0.0.0
---

# MUE-093 -- Meeting video playback

---

## 1. OVERVIEW

This scenario checks the screen capture controls of a meeting and the video they produce. It records a display during the fixture script, pauses and resumes the capture, stops it and plays the clip back. It matters because the capture is the only record of what was on screen.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- Microphone access for muesli is granted in System Settings.
- Screen Recording permission for muesli is granted in System Settings.
- A meeting transcription model is downloaded in **Models**.

- Feature ID: MUE-093
- Feature Name: Meeting video playback
- Scenario Objective: A confirmed screen capture starts, pauses, resumes, stops and the finished clip plays in the media area.
- Exact Prompt: `I want to record my screen during a meeting and then watch that clip back.`

### Exact Command Sequence

1. Choose **Start Meeting Recording** from the muesli menu in the menu bar.
2. Read the fixture script aloud for about fifteen seconds.
3. Open the **Details** popover in the meeting header and click **Record Screen…**.
4. In the sheet choose **Entire displays**, pick a display and click **Record Screen**.
5. Click **Pause screen**, then click **Resume screen**.
6. Click **Stop screen**.
7. Click the play button on the video that appears in the media area.
8. Choose **Stop Meeting Recording** from the muesli menu in the menu bar.

### Expected Signals

- Step 3: a sheet that reads **Choose what to record** opens.
- Step 4: the media area shows **Recording screen** beside a **Pause screen** button and a **Stop screen** button.
- Step 5: the label reads **Screen paused** with a **Resume screen** button, then **Recording screen** with **Pause screen** again.
- Step 6: **Saving screen recording…** shows for a moment while the **Recording screen** label is still there. Then both go away and a video appears in the media area.
- Step 7: the clip plays with its inline controls.
- Step 8: the muesli menu shows **Start Meeting Recording** again, so the recording has stopped.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the capture starts only after the sheet, the label switches between **Recording screen** and **Screen paused**, and the stopped clip plays in the media area.
- FAIL when **Record Screen…** opens no sheet, or the label never changes on pause, or no video appears or plays after **Stop screen**.

### Failure Triage

1. Check Screen Recording for muesli in System Settings, since a refusal leaves a **Review permissions** button in the media area.
2. Check that the Mac has at least 2 GB of free disk space.
3. Close any open dialog over the meeting window and try **Record Screen…** again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Screen Recording permission for muesli is refused.
- Undo: open the meeting and delete it with **Delete Meeting**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/meeting-media.md`](../../feature-catalog/meetings-library/meeting-media.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-093
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/meeting-media.md`
