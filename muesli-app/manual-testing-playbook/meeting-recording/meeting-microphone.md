---
title: "MUE-038 -- Meeting microphone capture"
description: "This scenario checks Meeting microphone capture for MUE-038: the meeting microphone records through a system input change and both parts reach the transcript."
version: 1.0.0.0
---

# MUE-038 -- Meeting microphone capture

---

## 1. OVERVIEW

This scenario checks that the **Automatic** meeting microphone records the meeting and follows a change of the Mac sound input while the meeting runs. It matters because the user's side of a meeting is lost when muesli keeps an input that no longer produces audio.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded with **Models**.
- Microphone access is granted for muesli in System Settings.
- A headset or another second audio input is connected and you can speak into it.
- In the **Meetings** settings pane the **Microphone** row reads **Automatic**.
- The fixture script is open and ready to read aloud.

- Feature ID: MUE-038
- Feature Name: Meeting microphone capture
- Scenario Objective: The meeting records from the system input, a change of the system input keeps recording and the transcript holds words from both inputs.
- Exact Prompt: `I want to record a meeting and switch from the Mac microphone to my headset while it records.`

### Exact Command Sequence

1. Open the menu bar icon and choose **Settings…**.
2. Choose **Meetings** and check that **Microphone** reads **Automatic** under **Transcription**.
3. Open the menu bar icon and choose **Start Meeting Recording**.
4. Read the opening line of the fixture script into the Mac built-in microphone.
5. Open System Settings and choose the headset as the sound input.
6. Return to muesli and read the budget line of the fixture script into the headset.
7. Click **Stop** in the meeting header.
8. Open the new meeting from **Meetings** and click **Transcript**.

### Expected Signals

- Step 2: the **Microphone** row reads **Automatic**.
- Step 3: the meeting header shows the coral **Recording** tag and **Stop**.
- Step 6: the header still shows the coral **Recording** tag and **Stop** after the input change.
- Step 8: the transcript holds the opening line and the budget line.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the meeting records through the input change and the transcript holds the words from both the built-in microphone and the headset.
- FAIL when the meeting stops when the system input changes, or the transcript misses the words spoken into the headset.

### Failure Triage

1. Check that **Microphone** reads **Automatic**, because a chosen device ignores the system input.
2. Check that the headset is the selected sound input while you speak into it.
3. Check that the meeting did not stop with an audio warning banner after the switch.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no second audio input is connected.
- Undo: set the Mac sound input back to the value you had before step 5, then open **Meetings** and delete the fixture meeting row.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/meeting-microphone.md`](../../feature-catalog/meeting-recording/meeting-microphone.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-038
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/meeting-microphone.md`
