---
title: "MUE-049 -- Speaker labeling failure signal"
description: "This scenario checks Speaker labeling failure signal for MUE-049: when speaker labeling of the system audio finds no speaker, every remote line keeps the fallback label and the meeting still finishes."
version: 1.0.0.0
---

# MUE-049 -- Speaker labeling failure signal

---

## 1. OVERVIEW

This scenario checks what the transcript shows when speaker labeling of the system audio finds no speaker: every remote line keeps the fallback label **Others** and the meeting still finishes with its transcript. The fork also writes the reason to a log that the installed app never shows, so this scenario checks the visible fallback and names the log in the blocker. A failed run cannot be forced from the app.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in Settings.
- Microphone access is granted to muesli in System Settings.
- A fixture audio file of part B exists and plays through the Mac's speakers.
- No meeting is recording.

- Feature ID: MUE-049
- Feature Name: Speaker labeling failure signal
- Scenario Objective: A meeting whose system speaker labeling finds no speaker still finishes with a transcript in which every remote line carries a label.
- Exact Prompt: `I want to know what the transcript shows when speaker labeling of the other side does not find a speaker.`

### Exact Command Sequence

1. Open the part B fixture audio file in QuickTime Player but do not play it yet.
2. Click **Meetings** in the sidebar, then start a meeting with **Quick Note**.
3. Wait for the running timer in the meeting header, then play part B through the Mac's speakers and read part A of the fixture script aloud.
4. Click **Stop**.
5. Wait for **Completed**.
6. Click **Transcript**.
7. Read the label on every remote line.

### Expected Signals

- Step 2: a new meeting opens.
- Step 3: the meeting header shows a red dot beside a running timer and part B is audible.
- Step 4: the status shows **Processing**.
- Step 5: the status shows **Completed**.
- Step 6: the transcript shows the part B lines.
- Step 7: every remote line carries a label, **Speaker 1** when one speaker was found and **Others** when none was.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the meeting reaches **Completed**, the transcript shows the part B lines and each of those lines reads **Others**, which is the fallback after a failed speaker labelling. Record `SKIP` when the lines carry numbered speaker labels, since no failure happened.
- FAIL when the meeting ends in **Needs attention**, the transcript is missing or a remote line has no speaker label.

### Failure Triage

1. Check that the system audio was not muted while part B played.
2. Check the **Transcript** view, not the notes.
3. Check that the remote lines all share one label. One label for the whole remote side is expected here.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example speaker labelling did not fail, and the app has no way to force that failure.
- Undo: open the fixture meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/system-diarization-failure.md`](../../feature-catalog/meeting-recording/system-diarization-failure.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-049
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/system-diarization-failure.md`
