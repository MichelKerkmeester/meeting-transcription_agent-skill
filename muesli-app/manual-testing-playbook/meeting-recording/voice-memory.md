---
title: "MUE-230 -- Voice memory"
description: "This scenario checks Voice memory for MUE-230: the Remember voices switch keeps one voice sample per speaker of an imported meeting and a second import of the same file adds none while the switch is off."
version: 1.0.0.0
---

# MUE-230 -- Voice memory

---

## 1. OVERVIEW

This scenario checks the **Remember voices** switch with an audio file that holds two voices. The first import stores one voice sample per speaker label, and naming those labels puts the samples on the fixture people. The run then turns the switch off and imports the same file again, which must add no sample. It matters because this switch alone decides whether the voices of a meeting stay on this Mac.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open.
- **Remember voices** is on. It sits in **Settings** under **Meetings** in the **Transcription** section and it also shows on **People**.
- A meeting transcription model is downloaded.
- A fixture audio file exists in a folder you choose. One person reads part A and a second person reads part B, so the file holds two voices.
- `Captain Teasel` and `Doctor Bramble` exist as people. **People** lists only people who already hold a voice sample, so add both with **Add people** in the imported meeting that step 2 opens.
- Neither person holds a voice sample. If one does, open the person on **People** and delete every row with the button whose help text reads **Delete this sample**.
- No meeting is recording and no model download is running.

- Feature ID: MUE-230
- Feature Name: Voice memory
- Scenario Objective: The first imported meeting keeps one voice sample for each named speaker and a second import of the same file with the switch off adds no sample.
- Exact Prompt: `I want muesli to remember the voices of my meetings so it can recognize the people who spoke later.`

### Exact Command Sequence

1. Open **Settings**, choose **Meetings** and read the **Remember voices** row in the **Transcription** section.
2. Click **Meetings** in the sidebar, press Command-K, choose **Import audio file…**, pick the fixture audio file in the panel titled **Import Audio File for Transcription** and click Open.
3. Wait for the new meeting to open, click **Transcript** and read the labels above the lines.
4. Click the `Speaker 1` label, choose **Who is this…**, type `Teasel` in **Search people** and click the `Captain Teasel` row.
5. Click the `Speaker 2` label, choose **Who is this…**, type `Bramble` in **Search people** and click the `Doctor Bramble` row.
6. Click **People** in the sidebar and read the **Voices** section.
7. Click the `Captain Teasel` row and read the sample row under the heading.
8. Click the scope menu right of the search field and choose **People**, then turn **Remember voices** off in the **Speaker names** section.
9. Click **Meetings** in the sidebar, press Command-K, choose **Import audio file…**, pick the same fixture audio file and click Open.
10. Click **People** in the sidebar and read the **Voices** section.

### Expected Signals

- Step 1: the **Transcription** section holds a **Remember voices** row, its description reads "Keeps one voice sample per speaker on this Mac to recognize people later." and the switch is on.
- Step 2: the panel closes and the **Meetings** page shows a **Preparing transcription** banner.
- Step 3: the lines carry numbered labels, and `Speaker 1` and `Speaker 2` sit above them.
- Step 4: a popover headed **Who is Speaker 1?** opens with a **Search people** field, and the label then reads `Captain Teasel`.
- Step 5: a popover headed **Who is Speaker 2?** opens in the same way and the label then reads `Doctor Bramble`.
- Step 6: **Voices** lists `Captain Teasel` and `Doctor Bramble`, each with a line under the name that holds the words **Last heard** and a date, and "1 voice sample" at the right edge of the row. The page shows no **Unnamed voices** section.
- Step 7: the heading reads `Captain Teasel`, the page reads "1 voice sample" and one row shows the meeting title above `Speaker 1`, the seconds of speech and the date.
- Step 8: the **Remember voices** switch turns off and **Voices** keeps its two rows.
- Step 9: the second meeting opens and its **Transcript** again carries `Speaker 1` and `Speaker 2`.
- Step 10: **Voices** still reads "1 voice sample" for both people and the page shows no **Unnamed voices** section.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the first import keeps one voice sample for each named speaker and the second import with the switch off adds no sample and no unnamed voice.
- FAIL when the **Remember voices** row is missing, when a named speaker of the first import holds no sample or when the second import adds a sample or an unnamed voice while the switch is off.

### Failure Triage

1. Check the **Remember voices** switch before each import, because that switch alone decides whether a sample is kept.
2. Open the person on **People** and check the sample row. A kept sample shows its label and its seconds of speech, and only a confirmed sample can name a voice later.
3. Read the two parts as two different people with a pause between the parts if the transcript carries no label at all, since a file the app hears as one voice keeps no labels.
4. Check that the named label held enough speech. A label of a few seconds may keep no usable sample, and the app names a speaker from a stored voice only when that sample came from a label with at least ten seconds of speech.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no fixture audio file with two voices is ready.
- Undo: turn **Remember voices** back on, then open each imported meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**. Deleting a meeting drops the voice samples it stored, so the two fixture samples go with their meetings. Leave every other voice on **People** alone and do not use **Forget this voice** or **Forget all voices**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-recording/voice-memory.md`](../../feature-catalog/meeting-recording/voice-memory.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting recording
- Playbook ID: MUE-230
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-recording/voice-memory.md`
