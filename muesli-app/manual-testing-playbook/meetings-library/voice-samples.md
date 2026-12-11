---
title: "MUE-239 -- Voice samples of a person"
description: "This scenario checks Voice samples of a person for MUE-239: a name confirmed on a speaker label becomes one stored sample, which opens with its meeting, plays its part of the kept recording and goes when the delete is confirmed."
version: 1.0.0.0
---

# MUE-239 -- Voice samples of a person

---

## 1. OVERVIEW

This scenario checks the samples a person collects on the **People** page. A name confirmed on a speaker label of an imported file stores that label as one sample. The person row then opens the sample with its meeting, its label, its length and its date. It matters because the samples are the only place where a user can hear the voice the app keeps and remove one sample without touching the meeting.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open.
- **Remember voices** under **Speaker names** on the **People** page is on. Note your value first, because a sample is kept only while it is on.
- A fixture audio file of the fixture script exists in a folder you choose. Part A and part B are read by two different people, so the file holds two voices.
- A meeting transcription model is downloaded and selected in Settings.
- `Captain Teasel` and `Doctor Bramble` hold no stored sample. The **Voices** list on the **People** page has no row for either name.

- Feature ID: MUE-239
- Feature Name: Voice samples of a person
- Scenario Objective: A confirmed name stores one sample that opens with its meeting, plays its part of the kept recording and goes when **Delete sample** is confirmed.
- Exact Prompt: `I want to hear the voice my Mac kept for a person and remove that sample when I no longer need it.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**.
2. In the panel titled **Import Audio File for Transcription**, choose the fixture audio file and click Open.
3. Click **Add people** in the meeting header, choose **Add person** then **Enter a name…**, type `Captain Teasel` and click **Add**.
4. Click `Captain Teasel` in the meeting header, choose **Add person** then **Enter a name…**, type `Doctor Bramble` and click **Add**.
5. Click the `Speaker 1` label on a transcript line, choose **Who is this…** and pick `Captain Teasel`.
6. Click the `Speaker 2` label on a transcript line, choose **Who is this…** and pick `Doctor Bramble`.
7. Click **People** in the sidebar, then click the `Captain Teasel` row under **Voices**.
8. Click the play button whose help text reads **Play sample**.
9. Click the trash button whose help text reads **Delete this sample**, then click **Delete sample**.

### Expected Signals

- Step 1: the action panel lists **Import audio file…**.
- Step 2: the **Meetings** page shows **Preparing transcription**, then the new meeting opens with **Notes** selected. Click **Transcript** to see lines that carry `Speaker 1` and `Speaker 2`.
- Step 3: the header control reads **Add people** and opens a popover headed **People**. Choosing **Enter a name…** opens an alert titled **Add person** with a **Name** field. After **Add**, the header shows `Captain Teasel`.
- Step 4: the header shows `Captain Teasel +1`.
- Step 5: the menu shows **Who is this…**. The picker is headed **Who is Speaker 1?** with a **Search people** field that lists both names. After the choice, the label reads `Captain Teasel` with no waveform mark.
- Step 6: every `Speaker 2` line reads `Doctor Bramble`.
- Step 7: **Voices** lists `Captain Teasel` and `Doctor Bramble`, each with `Last heard` and a date under the name and `1 voice sample` at the right edge of the row. The row opens a page headed `Captain Teasel` with the line `1 voice sample`. One row there shows the meeting title with a second line that starts `Speaker 1 · ` and reads the length of speech then a date.
- Step 8: the play button becomes a stop button whose help text reads **Stop sample**, the Mac plays the stored part of that meeting, then the sound stops and the button returns to play.
- Step 9: a dialog titled **Delete this voice sample?** says **The meeting and its transcript stay as they are.** and offers **Delete sample** and **Cancel**. **Delete sample** closes the person and returns to the page lists, where **Voices** no longer holds `Captain Teasel` and still holds `Doctor Bramble`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the sample row shows the meeting, the label, a length and a date, the play control plays that part of the recording and **Delete sample** removes the sample and returns to **Voices** without that person. The meeting keeps its transcript and `Captain Teasel` still stands on its `Speaker 1` line.
- FAIL when no sample appears after a confirmed name. Also fail when the row says the recording is not kept or **Delete sample** leaves the row in place. Fail too when a note reads **That sample could not be deleted.**

### Failure Triage

1. Check **Remember voices** under **Speaker names**. With it off no sample is kept, so a confirmed name leaves nothing to open.
2. Check that the transcript carries `Speaker 1` and `Speaker 2`. A file that the diarizer hears as one voice gives one label. Only a numbered label carries the menu.
3. Check that the name shows on the transcript label after the picker closes, since the sample belongs to that confirmed name. A label that never took the name stores no sample for the person.
4. Check the speech length on the sample row. A label with a second or two of speech still stores a sample, but it is a weak match for later meetings.
5. Check that the meeting still shows its audio player under the title. A meeting without the kept recording cannot play the sample.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded.
- Undo: on the **People** page open `Doctor Bramble` and use **Forget this voice** with **Forget voice**. Do the same for `Captain Teasel` if the row is still there. Then delete the imported fixture meeting with **Delete Meeting** and **Delete** and set **Remember voices** back to your value.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/voice-samples.md`](../../feature-catalog/meetings-library/voice-samples.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-239
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/voice-samples.md`
