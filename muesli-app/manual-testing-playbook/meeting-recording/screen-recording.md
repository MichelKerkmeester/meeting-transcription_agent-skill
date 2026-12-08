---
title: "MUE-044 -- Screen recording of a meeting"
description: "This scenario checks Screen recording of a meeting for MUE-044: a meeting records the screen into a clip that stays with the meeting and plays back."
version: 1.0.0.0
---

# MUE-044 -- Screen recording of a meeting

---

## 1. OVERVIEW

This scenario checks that a meeting that already records the microphone can also record the screen after a source is confirmed, and that the clip stays with the meeting. The video codec, the bit rate and the audio settings are internal and not checked here.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded with **Models**.
- Microphone access is granted for muesli in System Settings.
- The Screen Recording permission is granted for muesli in System Settings.
- At least `2 GB` of free disk space.
- Another app window is open on the display you will record.

- Feature ID: MUE-044
- Feature Name: Screen recording of a meeting
- Scenario Objective: The meeting records the chosen display into a clip, the clip stays with the meeting and it plays back what the screen showed.
- Exact Prompt: `I want to record my screen during a meeting and watch the clip again afterwards.`

### Exact Command Sequence

1. Open the menu bar icon and choose **Start Meeting Recording**.
2. Open the menu bar icon and choose **Record Screen…**.
3. Choose **Entire displays** in the sheet.
4. Click the card for the display you want to record.
5. Click **Record Screen**.
6. Switch to another app for a few seconds.
7. Click **Stop screen** in the meeting.
8. Click **Stop** in the meeting header.
9. Open **Meetings**, open the new row and press play on the clip.

### Expected Signals

- Step 2: a sheet titled **Record meeting screen** opens.
- Step 3: the sheet heads **Choose what to record** and the **Source** control offers **Windows** and **Entire displays**.
- Step 4: **Record Screen** is no longer dimmed after you pick a card.
- Step 5: the meeting shows **Recording screen** next to a **Pause screen** control.
- Step 7: the clip appears in the meeting with a play control.
- Step 9: the video plays and shows what your screen showed.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the clip records after you confirm a source, it stays with the meeting and it plays back what the screen showed.
- FAIL when **Record Screen** stays dimmed after a card is picked, the meeting records no clip, or the clip does not play.

### Failure Triage

1. Check that the **Screen Recording** row under **Permissions** in **Settings** reads **Granted**.
2. Check the free disk space, because a clip needs `2 GB` free.
3. Check that the meeting still records, because **Record Screen…** only appears while it does.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Screen Recording permission is not granted.
- Undo: open **Meetings** and delete the fixture meeting row, which also removes its clip.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/screen-recording.md`](../../feature-catalog/meeting-recording/screen-recording.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-044
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/screen-recording.md`
