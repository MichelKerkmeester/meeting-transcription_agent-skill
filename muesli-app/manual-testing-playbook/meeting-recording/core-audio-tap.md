---
title: "MUE-040 -- Core Audio tap capture"
description: "This scenario checks Core Audio tap capture for MUE-040: the System Audio permission row reports access and the default tap records another app."
version: 1.0.0.0
---

# MUE-040 -- Core Audio tap capture

---

## 1. OVERVIEW

This scenario checks that the General pane reports the System Audio permission and that a meeting started in a silent room captures sound played by another app. The private aggregate device, its two device names and its rebuild retry policy are internal and not checked here.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded with **Models**.
- Microphone access is granted for muesli in System Settings.
- Headphones are connected and selected as the sound output.
- The fixture audio file holds Part B of the fixture script.
- The fixture script is open and ready to read aloud.

- Feature ID: MUE-040
- Feature Name: Core Audio tap capture
- Scenario Objective: The General pane reports System Audio access and a meeting that starts in silence captures a file another app plays.
- Exact Prompt: `I want to check that muesli has system audio access and that my meeting records what another app plays.`

### Exact Command Sequence

1. Open the menu bar icon and choose **Settings…**.
2. Choose **General** and find **System Audio** under **Permissions**.
3. If the row shows **Grant**, click it and allow the request.
4. Open the menu bar icon and choose **Start Meeting Recording** while the room is silent.
5. Wait five seconds and look at the meeting header.
6. Play the fixture audio file into the headphones while you read Part A.
7. Click **Stop** in the meeting header.
8. Open **Meetings**, open the new row and click **Transcript**.

### Expected Signals

- Step 2: the **System Audio** row shows **Granted** or a **Grant** button.
- Step 3: the row changes to **Granted** after the request.
- Step 5: the header still shows the coral **Recording** tag and **Stop**.
- Step 8: the transcript holds a line with `four hundred and twenty tokens`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **System Audio** row reports **Granted** and the transcript holds a line from the sound that only another app played.
- FAIL when the **System Audio** row is missing while meetings use the tap, or no transcript line carries the played sound.

### Failure Triage

1. Check that the row reads **Granted** after the request, because the tap cannot capture without it.
2. Check that the headphones are the sound output and their volume is audible.
3. Check that the room stayed silent at step 4, because a failed tap start stops the meeting.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the System Audio permission is not granted on this Mac.
- Undo: open **Meetings** and delete the fixture meeting row.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/core-audio-tap.md`](../../feature-catalog/meeting-recording/core-audio-tap.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-040
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/core-audio-tap.md`
