---
title: "MUE-052 -- Chunk cut waits for the speech end"
description: "This scenario checks Chunk cut waits for the speech end for MUE-052: a live transcript line ends where the speech ends rather than at the maximum audio chunk length."
version: 1.0.0.0
---

# MUE-052 -- Chunk cut waits for the speech end

---

## 1. OVERVIEW

This scenario checks where a live transcript line ends when a person speaks for longer than the audio chunk limit. It matters because a cut in the middle of a sentence splits the transcript and drops words at the seam. The cut itself has no control and cannot be started by hand, so this scenario reads the line breaks in the **Live** view.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and chosen under **Final transcript** in the **Meetings** pane of Settings.
- **Microphone** and **System Audio** are granted in the **Permissions** section of Settings.
- The fixture script is in front of you, so you can read without a pause.
- No meeting is recording.

- Feature ID: MUE-052
- Feature Name: Chunk cut waits for the speech end
- Scenario Objective: A reading that lasts longer than five seconds without a pause stays in one **You** line that ends when the reading ends.
- Exact Prompt: `I want my live transcript to break at my pauses, not in the middle of a sentence.`

### Exact Command Sequence

1. Open Muesli, click **Meetings** in the sidebar and then click **All Meetings**.
2. Click the round button at the bottom right and wait until the header shows a running timer.
3. Click **Live**.
4. Read `Then we keep the Kestrelite frames and drop the painted glass` aloud slowly, so the reading lasts about seven seconds.
5. Stop speaking and wait until a **You** line appears.

### Expected Signals

- Step 2: the new meeting opens and its header shows a red dot beside a running timer.
- Step 3: the **Live** view is empty and waits for sound.
- Step 4: no **You** line appears during the first six seconds, while you are still speaking.
- Step 5: one **You** line holds the whole reading.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **You** line appears only after you stop speaking and holds the whole phrase you read.
- FAIL when a **You** line appears while you are still speaking or the reading lands in two lines with the break inside the phrase.

### Failure Triage

1. Repeat with a stopwatch and check that the reading lasts between five and eight seconds.
2. Read one short phrase and check that a single **You** line holds it.
3. Check that **Live** is selected and that a line appears at all after you stop.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the **Live** view stays empty because no meeting audio reaches the transcript.
- Undo: click **Stop**, wait until the **Resume** button is shown, then click **More actions**, choose **Delete Meeting** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/forced-chunk-rotation.md`](../../feature-catalog/meeting-recording/forced-chunk-rotation.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-052
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/forced-chunk-rotation.md`
