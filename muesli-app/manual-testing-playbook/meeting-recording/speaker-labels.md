---
title: "MUE-047 -- Speaker labels"
description: "This scenario checks Speaker labels for MUE-047: every transcript line carries a speaker label, and the microphone voice and the played-back voice get different labels."
version: 1.0.0.0
---

# MUE-047 -- Speaker labels

---

## 1. OVERVIEW

This scenario checks that every transcript line starts with a time and a speaker label, with the microphone voice reading **You** and the voice from the Mac's speakers reading a separate label. It matters because a transcript without labels cannot be attributed to a person. A call with two remote voices, where the labels read **Speaker 1** and **Speaker 2**, needs a real call and cannot be set up from the app.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in Settings.
- Microphone access is granted to muesli in System Settings.
- A fixture audio file of part B exists and plays through the Mac's speakers.
- **Identify in-room speakers** is off in Settings.
- No meeting is recording.

- Feature ID: MUE-047
- Feature Name: Speaker labels
- Scenario Objective: The transcript of a meeting with one microphone voice and one played-back voice labels every line with its speaker.
- Exact Prompt: `I want each line of my meeting transcript to tell me who spoke it.`

### Exact Command Sequence

1. Open the part B fixture audio file in QuickTime Player but do not play it yet.
2. Click **Meetings** in the sidebar, then start a meeting with **Quick Note**.
3. Wait for the running timer in the meeting header, then start playback of part B through the Mac's speakers.
4. Read part A of the fixture script aloud at a normal pace.
5. Click **Stop** when both parts end.
6. Wait for **Completed**.
7. Click **Transcript**.

### Expected Signals

- Step 2: a new meeting opens.
- Step 3: the meeting header shows a red dot beside a running timer and part B is audible.
- Step 5: the status shows **Processing**.
- Step 6: the status shows **Completed**.
- Step 7: each line shows a time and a label. The lines you read show **You** and the played-back lines show a speaker label such as **Speaker 1**, or **Others** when no speaker was found.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when every line carries a time and a speaker label, the lines you read show **You** and the played-back lines show a label other than **You**.
- FAIL when a line has no speaker label, a line you read is not **You** or a played-back line is labelled **You**.

### Failure Triage

1. Check that part B played through the Mac's speakers and not through headphones.
2. Check the **Transcript** view, not the notes.
3. Check whether the played-back lines all share one label. One label is expected for one remote voice.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture audio file of part B is missing, and a second remote voice cannot be added from the app.
- Undo: open the fixture meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/speaker-labels.md`](../../feature-catalog/meeting-recording/speaker-labels.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-047
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/speaker-labels.md`
