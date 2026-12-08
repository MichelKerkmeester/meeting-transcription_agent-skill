---
title: "MUE-039 -- System audio capture"
description: "This scenario checks System audio capture for MUE-039: sound played by another app reaches the meeting as system audio."
version: 1.0.0.0
---

# MUE-039 -- System audio capture

---

## 1. OVERVIEW

This scenario checks that sound played by another app reaches the meeting as system audio while the microphone records the room. The fixture audio plays into headphones so the microphone cannot pick it up, which means a transcript line from the played part can only come from system audio. The ScreenCaptureKit backend runs only when the Core Audio tap is off, which has no control in the app, so the backend itself cannot be chosen by hand.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded with **Models**.
- Microphone access and the system audio permission are granted for muesli in System Settings.
- Headphones are connected and selected as the sound output.
- The fixture audio file holds Part B of the fixture script.
- The fixture script is open and ready to read aloud.

- Feature ID: MUE-039
- Feature Name: System audio capture
- Scenario Objective: A meeting that records a played file and a live voice saves a transcript with words from both sources.
- Exact Prompt: `I want a meeting to capture the sound another app plays as well as my own microphone.`

### Exact Command Sequence

1. Put the headphones on.
2. Open the fixture audio file in a player and leave it paused at the start.
3. Open the menu bar icon and choose **Start Meeting Recording**.
4. Play the fixture audio file, which sends Part B into the headphones.
5. Read Part A of the fixture script aloud at the same time.
6. Click **Stop** in the meeting header when both parts end.
7. Open the new meeting from **Meetings** and click **Transcript**.

### Expected Signals

- Step 3: the muesli window opens on the new meeting and the header shows **Stop**.
- Step 5: the meeting keeps recording while the file plays.
- Step 7: the transcript holds the words of Part A and a line with `four hundred and twenty tokens`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the transcript holds a line with `four hundred and twenty tokens`, which only the headphones played.
- FAIL when no transcript line carries the played part, even though the file played during the recording.

### Failure Triage

1. Check that the headphones are the selected sound output and their volume is audible.
2. Check that **System Audio** reads **Granted** in **Settings** under **General**.
3. Play the file before the meeting to confirm that the file itself is audible.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the system audio permission is missing so other apps stay silent in the meeting.
- Undo: open **Meetings** and delete the fixture meeting row.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/system-audio-capture.md`](../../feature-catalog/meeting-recording/system-audio-capture.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-039
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/system-audio-capture.md`
