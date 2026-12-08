---
title: "MUE-059 -- Meeting detection"
description: "This scenario checks Meeting detection for MUE-059: a call on a listed platform starts a meeting recording with no card on screen."
version: 1.0.0.0
---

# MUE-059 -- Meeting detection

---

## 1. OVERVIEW

This scenario checks what muesli does when the microphone and a meeting page in a browser are active together and the platform is listed for automatic recording. The call must record at once and no **Meeting detected** card may appear, because the card is only the fallback for every other call.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open. No meeting recording is running.
- In **Settings** under **Meetings**, **Auto-detected meetings** is switched on.
- In **Settings** under **Meetings**, the **Transcription** section shows a model in the **Final transcript** row, not **No downloaded models**.
- In **Settings** under **General**, the **Permissions** section shows **Granted** next to **Microphone** and next to **Accessibility**.
- Voice Memos can record, so its own microphone request is already answered.
- The Google Meet platform is listed for automatic recording of detected meetings. No screen in the app edits that list, so record `SKIP` when it is not listed.
- No calendar event starts within the next five minutes.

- Feature ID: MUE-059
- Feature Name: Meeting detection
- Scenario Objective: A detected call on the listed platform starts a meeting recording and shows no detected meeting card.
- Exact Prompt: `I want a call on my usual platform to start recording by itself, with no card to click.`

### Exact Command Sequence

1. Open Voice Memos.
2. Start a new audio recording in Voice Memos.
3. Read part A of the fixture script aloud.
4. In Safari, open `https://meet.google.com/abc-defg-hij`.
5. Watch the top right corner of the screen for 30 seconds.
6. Click the muesli icon in the menu bar.

### Expected Signals

- Step 5: no card appears in the top right corner, so no **Meeting detected** title shows anywhere.
- Step 6: the menu lists **Stop Meeting Recording** and **Discard Meeting Recording...** in place of **Start Meeting Recording**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when no **Meeting detected** card appears and the menu shows that a meeting recording has started.
- FAIL when the **Meeting detected** card appears for the call or no meeting recording starts.

### Failure Triage

1. Check the **Final transcript** row and the **Microphone** permission, since a missing model or a refused microphone stops the recording before it begins.
2. Click the muesli icon and look for **Start Meeting Recording**, which means the platform is not listed after all.
3. Close and reopen muesli and repeat steps 4 to 6, in case the browser page arrived while the app was busy.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Google Meet platform is not listed for automatic recording.
- Undo: Click the muesli icon, choose **Discard Meeting Recording...** and confirm with **Discard**. Then stop the Voice Memos recording and delete it.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/meeting-detection-signals.md`](../../feature-catalog/meeting-detection/meeting-detection-signals.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-059
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/meeting-detection-signals.md`
