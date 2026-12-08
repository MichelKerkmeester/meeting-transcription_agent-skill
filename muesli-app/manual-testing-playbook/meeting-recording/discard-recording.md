---
title: "MUE-056 -- Discard a recording"
description: "This scenario checks Discard a recording for MUE-056: the discard control stops a live recording, offers the notes choice and keeps the typed note on a Note only meeting."
version: 1.0.0.0
---

# MUE-056 -- Discard a recording

---

## 1. OVERVIEW

This scenario checks the confirmation behind **Discard recording** and what happens to a note typed during the meeting. It matters because the alert is the last chance to keep that note before the captured audio is thrown away.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and chosen under **Final transcript** in the **Meetings** pane of Settings.
- **Microphone** and **System Audio** are granted in the **Permissions** section of Settings.
- No meeting is recording.

- Feature ID: MUE-056
- Feature Name: Discard a recording
- Scenario Objective: Discarding a live recording with the notes box left clear keeps the typed note and turns the meeting into a Note only row.
- Exact Prompt: `I want to stop a meeting I just started and throw the audio away but keep the note I typed.`

### Exact Command Sequence

1. Open Muesli, click **Meetings** in the sidebar and then click **All Meetings**.
2. Click the round button at the bottom right and wait until the header shows a running timer.
3. Click into the empty note area below the recording controls and type `Kestrelite frames stay`.
4. Click the X button in the header, whose help text reads **Discard recording**.
5. Click the **Manual notes** checkbox.
6. Click the **Manual notes** checkbox again.
7. Click **Discard Recording**.

### Expected Signals

- Step 2: the new meeting opens with a running timer in the header and an X button beside **Stop**.
- Step 3: the note area holds the note you typed.
- Step 4: an alert titled **Discard recording?** opens with the text **This will stop the meeting. Choose whether to delete the written notes too.** and a **Will delete:** list.
- Step 5: the main button reads **Discard**, while **Recording audio** is ticked and greyed and **Manual notes** is ticked.
- Step 6: the main button reads **Discard Recording** again and **Manual notes** is clear.
- Step 7: the status chip reads **Note only** and the note is still in the note area.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the alert offers the notes choice, the main button title follows the box and the meeting stays as **Note only** with the typed note.
- FAIL when no alert appears, the meeting disappears together with the note or the note is gone after **Discard Recording**.

### Failure Triage

1. Check the note is still in the box before you click the X button.
2. Repeat with a fresh recording and watch the main button title while you toggle **Manual notes**.
3. Check that the header shows the running timer and not **Preparing** before you click the X button.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the header never shows a running timer, so the X button stays disabled.
- Undo: open the fixture meeting, click **Delete** in the header and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/discard-recording.md`](../../feature-catalog/meeting-recording/discard-recording.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-056
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/discard-recording.md`
