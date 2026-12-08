---
title: "MUE-064 -- Detected meeting prompt"
description: "This scenario checks Detected meeting prompt for MUE-064: the card names the call, pauses its countdown under the pointer and starts a recording."
version: 1.0.0.0
---

# MUE-064 -- Detected meeting prompt

---

## 1. OVERVIEW

This scenario checks the card muesli shows for a call that is not listed for automatic recording: its two lines, its countdown bar, the pause under the pointer and the recording its button starts. Without that fallback, a detected call on any other platform would have no way to start.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open. No meeting recording is running.
- In **Settings** under **Meetings**, **Auto-detected meetings** is switched on.
- In **Settings** under **Meetings**, the **Transcription** section shows a model in the **Final transcript** row, not **No downloaded models**.
- In **Settings** under **General**, the **Permissions** section shows **Granted** next to **Microphone** and next to **Accessibility**.
- No platform is listed for automatic recording of detected meetings. No screen in the app edits that list, so record `SKIP` when a platform is listed.
- No calendar event starts within the next five minutes.

- Feature ID: MUE-064
- Feature Name: Detected meeting prompt
- Scenario Objective: The detected meeting card names the platform, holds while the pointer rests on it and starts a meeting recording from its button.
- Exact Prompt: `I want to see what muesli offers when it notices a call by itself.`

### Exact Command Sequence

1. In Safari, open `https://meet.google.com/abc-defg-hij`.
2. When the card appears near the top right, read its two lines and its button.
3. Rest the pointer on the card and keep it still for 20 seconds.
4. Move the pointer off the card.
5. Click **Start Transcribing** before the countdown ends.
6. Click the muesli icon in the menu bar.

### Expected Signals

- Step 2: the card shows **Meeting detected** with **Google Meet** under it, a thin blue bar along its bottom edge and a **Start Transcribing** button.
- Step 3: the card stays on screen past 15 seconds and the blue bar stops shrinking.
- Step 4: the bar shrinks again from the point where it stopped.
- Step 5: the card fades out and disappears.
- Step 6: the menu lists **Stop Meeting Recording** in place of **Start Meeting Recording**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card shows **Meeting detected** with **Google Meet** below it and a **Start Transcribing** button and the bar pauses under the pointer and the click starts a meeting recording.
- FAIL when no card appears within a minute or the card shows no **Meeting detected** or no **Google Meet** or no **Start Transcribing** button or the bar keeps shrinking under the pointer or the click starts no recording.

### Failure Triage

1. Check that Safari is the frontmost app and that the address bar still shows the fixture link.
2. Check the **Final transcript** row and the **Microphone** permission, since a missing model stops the recording with an alert instead.
3. Check that no platform is listed for automatic recording, since a listed platform records with no card at all.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded.
- Undo: Click the muesli icon, choose **Discard Meeting Recording...** and confirm with **Discard**. Then close the tab in Safari.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-detection/detection-notification.md`](../../feature-catalog/meeting-detection/detection-notification.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting detection
- Playbook ID: MUE-064
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-detection/detection-notification.md`
