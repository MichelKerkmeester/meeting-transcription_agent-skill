---
title: "MUE-042 -- Transcript beside the indicator"
description: "This scenario checks Transcript beside the indicator for MUE-042: resting the pointer on the floating pill shows a live transcript panel beside it."
version: 1.0.0.0
---

# MUE-042 -- Transcript beside the indicator

---

## 1. OVERVIEW

This scenario checks that the floating recording pill opens a compact live transcript panel on hover and that the panel controls act on the running meeting. It matters because the panel is the only transcript a user sees without leaving the app that the meeting runs in.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded with **Models**.
- Microphone access is granted for muesli in System Settings.
- In **Settings** under **Appearance**, the recording indicator style is **Classic**.
- In **Settings** under **Meetings**, **Show transcript on hover** is on.
- The fixture script is open and ready to read aloud.

- Feature ID: MUE-042
- Feature Name: Transcript beside the indicator
- Scenario Objective: Resting the pointer on the pill shows a panel with the live captions and its header controls hide the panel without ending the meeting.
- Exact Prompt: `I want to hover the recording pill during a meeting and read the transcript right there.`

### Exact Command Sequence

1. Open the menu bar icon and choose **Start Meeting Recording**.
2. Read the first two lines of the fixture script aloud.
3. Move the pointer onto the floating recording pill and rest it there.
4. Read the panel header and the captions in it.
5. Click the chevron whose help text reads **Hide live transcript**.
6. Click **Stop** in the meeting header.

### Expected Signals

- Step 3: a panel appears beside the pill and its header reads **Live transcript**.
- Step 4: the panel lists your captions in order and a dot with **Live** sits next to the pause control.
- Step 5: the panel disappears and the meeting keeps recording.
- Step 6: the meeting stops.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when resting the pointer on the pill shows the **Live transcript** panel with your captions, and its chevron hides the panel without stopping the meeting.
- FAIL when no panel appears on hover, the panel shows no captions while you speak, or the chevron ends the recording.

### Failure Triage

1. Check that **Show transcript on hover** is on under **Meetings**.
2. Check that the indicator style is **Classic**, because the notch hosts its own panel.
3. Move the pointer off the pill and back, because a hidden panel stays hidden until the pointer leaves.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Show transcript on hover is off so no panel opens.
- Undo: open **Meetings** and delete the fixture meeting row.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/floating-transcript.md`](../../feature-catalog/meeting-recording/floating-transcript.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-042
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/floating-transcript.md`
