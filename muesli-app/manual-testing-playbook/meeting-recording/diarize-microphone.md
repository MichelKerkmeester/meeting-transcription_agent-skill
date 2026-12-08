---
title: "MUE-048 -- Identify in-room speakers"
description: "This scenario checks Identify in-room speakers for MUE-048: with the option on, the microphone lines of an in-room meeting carry a label for each local speaker."
version: 1.0.0.0
---

# MUE-048 -- Identify in-room speakers

---

## 1. OVERVIEW

This scenario checks the **Identify in-room speakers** option: with it on, a meeting with two voices at one microphone labels the microphone lines **Local speaker 1** and **Local speaker 2** instead of **You**. It matters because an in-person meeting has no separate track for each person.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in Settings.
- Microphone access is granted to muesli in System Settings.
- A second person is in the room and can read part B aloud into the same microphone.
- **Identify in-room speakers** is off in Settings.
- No meeting is recording.

- Feature ID: MUE-048
- Feature Name: Identify in-room speakers
- Scenario Objective: A meeting with two in-room voices splits the microphone lines into **Local speaker 1** and **Local speaker 2**.
- Exact Prompt: `I want my in-person meeting to show which of the two people in the room said each line.`

### Exact Command Sequence

1. Open **Settings** and choose **Meetings**.
2. In the **Transcription** section, note the current state of **Identify in-room speakers** and turn it on.
3. Click **Meetings** in the sidebar, then start a meeting with **Quick Note**.
4. Read part A of the fixture script aloud at a normal pace.
5. Let the second person read part B aloud at a normal pace.
6. Click **Stop**.
7. Wait for **Completed**, then click **Transcript**.

### Expected Signals

- Step 2: the toggle turns on.
- Step 3: the meeting header shows a red dot beside a running timer.
- Step 6: the floating indicator shows **Identifying Speakers** while the meeting processes.
- Step 7: the microphone lines show **Local speaker 1** and **Local speaker 2**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when at least one microphone line is labelled **Local speaker 1** and at least one is labelled **Local speaker 2**.
- FAIL when every microphone line is labelled **You**, so the two in-room voices were not split.

### Failure Triage

1. Check that **Identify in-room speakers** is still on.
2. Check that each reader spoke for at least five seconds.
3. Check that both readers used the same microphone.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no second person is in the room to read part B.
- Undo: turn **Identify in-room speakers** back to the state you noted, then open the fixture meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/diarize-microphone.md`](../../feature-catalog/meeting-recording/diarize-microphone.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-048
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/diarize-microphone.md`
