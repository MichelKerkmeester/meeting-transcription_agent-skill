---
title: "MUE-236 -- Speaker names after a re-transcription"
description: "This scenario checks Speaker names after a re-transcription for MUE-236: a re-transcription keeps a confirmed name on the voice that carries it and lists the confirmed person it cannot place, who is then handed a free label."
version: 1.0.0.0
---

# MUE-236 -- Speaker names after a re-transcription

---

## 1. OVERVIEW

This scenario checks the speaker names of a meeting after its saved audio is transcribed again. It imports the fixture audio file, gives each of the two voices a person, forgets the voice of one person and runs the audio through a meeting model a second time. It matters because the new pass numbers the speakers afresh. A name must follow the voice it was taught for. A person the new pass cannot place must be listed for the reader instead of vanishing.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded in **Models**.
- A fixture audio file of the fixture script exists in a folder you choose and plays with speech. Part A and part B are read by two different people, so the file holds two voices.
- **Remember voices** is **On** in **People** under **Speaker names**. The default is **On**.
- No meeting is recording and no model download is running.
- **People** lists neither fixture person with a voice sample. The steps forget the voice of `Doctor Bramble`.

- Feature ID: MUE-236
- Feature Name: Speaker names after a re-transcription
- Scenario Objective: A re-transcription keeps a confirmed name on the label that holds its voice and lists the confirmed person whose voice is gone so a reader can hand that person a free label.
- Exact Prompt: `I renamed the speakers of a meeting and I want to run the audio again without losing those names.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**. Choose the fixture audio file in the panel titled **Import Audio File for Transcription** and click Open.
2. When the new meeting opens, click **Add people** in the meeting header, click **Add person**, choose **Enter a name…**, type `Captain Teasel` in **Name** and click **Add**. Then click the same header control again and add `Doctor Bramble` the same way.
3. Click **Transcript**, then click the `Speaker 1` label at the top of a bubble, choose **Who is this…** and click `Captain Teasel`.
4. Click the `Speaker 2` label at the top of a bubble, choose **Who is this…** and click `Doctor Bramble`.
5. Click **People** in the sidebar, click the `Doctor Bramble` row under **Voices**, click **Forget this voice**, then confirm **Forget voice**.
6. Click **Meetings** in the sidebar, open the imported meeting and click **Transcript**.
7. Click **Re-transcribe** in the meeting header and choose the downloaded meeting model.
8. Click **Re-transcribe** in the dialog.
9. Watch the strip below the header until it reads **Re-transcription complete**.
10. Read the speaker labels in the transcript, then click **Assign to…** on the `Doctor Bramble` row and choose a label from the menu.

### Expected Signals

- Step 1: the panel closes, the **Meetings** page shows a **Preparing transcription** banner and the new meeting opens with an audio player under the title.
- Step 2: the header control stops reading **Add people** and shows one of the two names with **+1**.
- Step 3: the label above the first bubble reads `Captain Teasel`.
- Step 4: the other label reads `Doctor Bramble`.
- Step 5: the page shows `Doctor Bramble`, **1 voice sample** and the button **Forget this voice**. After **Forget voice** the **Voices** list no longer lists `Doctor Bramble`.
- Step 6: the transcript shows `Captain Teasel` on one label and `Doctor Bramble` on the other. The **Transcript** side of the picker is selected.
- Step 7: a menu lists the names of the downloaded meeting models.
- Step 8: a dialog titled **Re-transcribe saved recording?** opens with a **Re-transcribe** button and a **Cancel** button. After the click the dialog closes and the strip reads **Preparing model…** with a **Cancel** button.
- Step 9: the strip shows a growing percentage and the first words of the new text, then reads **Re-transcription complete** and offers **Dismiss**.
- Step 10: above the transcript the heading **Not matched after re-transcription** lists `Doctor Bramble`, with an **Assign to…** menu that offers only the numbered labels of the new transcript which hold no name, and a dismiss button whose tooltip reads **Dismiss**. No label reads `Doctor Bramble` and one label reads `Captain Teasel`. After the choice the row leaves the list and the label you chose reads `Doctor Bramble`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the run ends with **Re-transcription complete**, one label still reads `Captain Teasel` and choosing a label for the `Doctor Bramble` row names that label and removes the row.
- FAIL when the **Not matched after re-transcription** heading never appears, the `Doctor Bramble` row offers no label or no label reads `Captain Teasel` after the run.

### Failure Triage

1. Open **People** and check that `Captain Teasel` holds one voice sample with 10 s of speech or more and that `Doctor Bramble` holds none. The steps forget his voice on purpose.
2. Check that **Remember voices** and **Name speakers automatically** are **On** under **Speaker names** on **People**.
3. If the transcript shows a chip reading `Speaker 1 may be Captain Teasel` instead of the name, the match only reached the suggestion floor. Accept it with the checkmark whose help text reads **Use this name** and run the re-transcription again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded.
- Undo: click **Dismiss** on the strip if it shows, click **Meetings** in the sidebar, open the imported meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**. That removes the meeting and the voice samples these steps stored for the two fixture people. No setting was changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/re-transcription-speaker-names.md`](../../feature-catalog/meetings-library/re-transcription-speaker-names.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-236
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/re-transcription-speaker-names.md`
