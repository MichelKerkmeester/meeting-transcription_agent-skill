---
title: "MUE-057 -- Recording file format"
description: "This scenario checks Recording file format for MUE-057: the Recording format choice decides whether the saved meeting audio ends in .wav or .m4a, and the default WAV keeps two channels."
version: 1.0.0.0
---

# MUE-057 -- Recording file format

---

## 1. OVERVIEW

This scenario checks that the **Recording format** setting decides the file type of the audio muesli saves, which matters because a WAV keeps full quality and both sides on separate channels while an M4A takes less space. The **Recording format** row appears only when **Save meeting recording** is not set to `Never`. A fresh setting saves **WAV (lossless)**.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and chosen under **Final transcript** in the **Meetings** pane of Settings.
- **Microphone** and **System Audio** are granted in the **Permissions** section of Settings.
- No meeting is recording.

- Feature ID: MUE-057
- Feature Name: Recording file format
- Scenario Objective: With the default format WAV, the next saved meeting recording is a two-channel .wav file that Finder shows selected after **Show recording in Finder**.
- Exact Prompt: `I want to choose the file type of my meeting recordings and then confirm the saved file matches.`

### Exact Command Sequence

1. Open Settings and click **Meetings**. Note the **Save meeting recording** value and, if the row is there, the **Recording format** value.
2. Set **Save meeting recording** to `Always`.
3. Confirm **Recording format** shows **WAV (lossless)**. On a fresh setting it shows that value without a change.
4. Click **Meetings** in the sidebar.
5. Press Command-N on the **Meetings** list to start a meeting.
6. Read the first two lines of the fixture script aloud.
7. Click **Stop** and wait until the **Notes** and **Transcript** switch is shown.
8. Press Command-K and choose **Show recording in Finder**.

### Expected Signals

- Step 1: the **Recording** group holds **Save meeting recording** and **Recording format** is missing when that value is `Never`.
- Step 2: a **Recording format** row appears below **Save meeting recording**.
- Step 3: the **Recording format** pop-up shows **WAV (lossless)**, the default, without a change.
- Step 5: a new meeting opens and its header shows a red dot beside a running timer.
- Step 7: the **Processing** tag is gone and the **Notes** and **Transcript** switch is shown.
- Step 8: Finder opens with one file selected and the file name ends in `.wav`. Get Info shows two channels, and `afinfo <file>` also lists 2 channels.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Recording format** row follows the save setting and a fresh setting saves a file whose name ends in `.wav` with two channels.
- FAIL when no recording file is saved, the file name ends in another extension, the file holds one channel or **Show recording in Finder** is missing from the panel.

### Failure Triage

1. Check **Save meeting recording** still holds `Always` and not `Never`.
2. Open the meeting and check that its recording player shows, since the player appears only for a meeting with a saved recording file.
3. Check the meeting finished, so the panel lists **Resume recording** before you press Command-K.
4. Check the saved file with `afinfo`. A one-channel file comes from an older recording or from a writer that opened with one channel.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting audio is saved because **Save meeting recording** stays on `Never`.
- Undo: set **Recording format** and **Save meeting recording** back to the values you noted, then delete the fixture meeting with **Delete meeting…** in the Command-K panel.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/recording-format.md`](../../feature-catalog/meeting-recording/recording-format.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-057
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/recording-format.md`
