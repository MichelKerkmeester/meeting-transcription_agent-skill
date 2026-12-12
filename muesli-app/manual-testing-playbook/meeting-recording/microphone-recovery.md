---
title: "MUE-058 -- Microphone recovery"
description: "This scenario checks Microphone recovery for MUE-058: a silent microphone during a meeting raises a warning banner that clears once the voice returns."
version: 1.0.0.0
---

# MUE-058 -- Microphone recovery

---

## 1. OVERVIEW

This scenario checks the warning banner that appears when the microphone stops delivering sound while the meeting still hears the Mac. It matters because the transcript then quietly loses your side of the meeting. The recovery attempt behind the banner runs on its own and cannot be started by hand, so this scenario checks the banner and the words that follow it.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and chosen under **Final transcript** in the **Meetings** pane of Settings.
- **Microphone** and **System Audio** are granted in the **Permissions** section of Settings.
- A fixture audio file of part B exists in a folder you can play from.
- The Mac speakers are loud enough for the meeting to hear the played file.
- No meeting is recording.

- Feature ID: MUE-058
- Feature Name: Microphone recovery
- Scenario Objective: Silencing the microphone while the Mac plays audio raises the silent microphone banner and speaking again clears it.
- Exact Prompt: `I want to see the warning when my microphone stops picking up my voice during a meeting.`

### Exact Command Sequence

1. Open Muesli, click **Meetings** in the sidebar and then click **All Meetings**.
2. Press Command-N on the **Meetings** list and wait until the header shows a running timer.
3. Click **Live**.
4. Play the fixture audio file of part B through the Mac speakers and read part A aloud.
5. Open System Settings, click Sound, note the current input volume of the chosen input and drag that volume to zero.
6. Watch the meeting header for ten seconds.
7. Raise the input volume back and read part A aloud again.
8. Watch the meeting header and the **Live** view for fifteen seconds.

### Expected Signals

- Step 2: the new meeting opens and its header shows a red dot beside a running timer.
- Step 4: lines from the played audio and from your voice appear in the **Live** view.
- Step 6: an orange banner with a warning triangle appears in the header, reading **Microphone audio is silent. This meeting transcript may miss your side.**
- Step 8: the banner is gone and new lines with your words appear in the **Live** view.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the silent microphone banner appears while your voice is gone and clears after speech returns.
- FAIL when no banner appears while the microphone is silent or the banner stays after speech returns.

### Failure Triage

1. Check the **Microphone** row in **Permissions** and that the **Microphone** setting in the **Meetings** pane names the input you silenced.
2. Check the played file was loud enough for the Mac to pick it up while your voice was gone.
3. If the Sound pane shows no input volume slider for that device, choose another input in the **Microphone** setting and repeat.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Mac cannot play the fixture audio file while the meeting records.
- Undo: set the input volume back to its old value, click **Stop** and wait until the **Notes** and **Transcript** switch shows. Then press Command-K, choose **Delete meeting…** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/microphone-recovery.md`](../../feature-catalog/meeting-recording/microphone-recovery.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-058
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/microphone-recovery.md`
