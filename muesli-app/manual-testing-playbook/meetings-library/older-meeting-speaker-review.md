---
title: "MUE-237 -- Review older meetings for speaker names"
description: "This scenario checks Review older meetings for speaker names for MUE-237: a meeting imported without a stored voice is diarized again and proposes a name taught by a second import, which the runner accepts and then undoes from the sheet, and a later pass the runner undoes from the People page after its sheet closed."
version: 1.0.0.0
---

# MUE-237 -- Review older meetings for speaker names

---

## 1. OVERVIEW

This scenario checks the review that names the speakers of an older meeting. It imports the fixture audio file once while voice memory is on and names one of its labels with **Who is this…**. It then imports the same file again while voice memory is off, so the second meeting keeps no voice sample. The review diarizes that second meeting again and proposes the name the first import taught. It matters because a meeting saved before voice memory was on holds no stored voice, so its labels can never be named by any other route.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in Settings.
- A fixture audio file of the fixture script exists in a folder you choose. Part A and part B are read by two different people, so the file holds two voices. A single reader gives no speaker labels and this scenario has nothing to name.
- **Remember voices** on the **People** page reads **On**. Note your value first.
- No meeting is recording and no model download is running.

- Feature ID: MUE-237
- Feature Name: Review older meetings for speaker names
- Scenario Objective: The one older fixture meeting is offered to the review, a name from the stored voice is accepted and the undo of the review removes it, and a later pass stays undoable from the People page after its sheet closed.
- Exact Prompt: `I want muesli to listen again to an older meeting and suggest which person each speaker was.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**, then pick the fixture audio file.
2. Click **Add people** in the meeting header, choose **Add person** and **Enter a name…**, type `Captain Teasel` and click **Add**.
3. Click the people control on the meeting header, choose **Add person** and **Enter a name…**, type `Doctor Bramble` and click **Add**.
4. Click **Transcript**, click the **Speaker 1** label above a transcript line, choose **Who is this…** and click `Captain Teasel`.
5. Click **People** in the sidebar and click the switch on the **Remember voices** row to turn it off.
6. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**, then pick the same fixture audio file again.
7. Click **People** in the sidebar and choose **On** on the **Remember voices** row.
8. Click **Review…** in the **Older meetings** section and read the line under the description.
9. Click **Start review** only when that line reads **1 meeting to review.** With any other number, record `SKIP` and go to the Undo line.
10. Click **Accept** on the row that names `Captain Teasel`, then click **Undo this review** and **Done**.
11. Click **Review…** in the **Older meetings** section, click **Start review** again, and when one row appears click **Accept** on it and click **Done**.
12. Read the **Older meetings** section of the **People** page, read the row **Undo last review** and click **Undo**.
13. Click **Review…**, read the line under the description and click **Done**.

### Expected Signals

- Step 1: the action panel lists **Import audio file…**. The panel is titled **Import Audio File for Transcription**. The new meeting opens with **Notes** selected.
- Step 2: the header control opens a popover titled **People** whose **Add person** menu offers **Enter a name…**. The alert is titled **Add person** with a **Name** field and an **Add** button. The header control then reads `Captain Teasel`.
- Step 3: the header control adds **+1** beside the first name.
- Step 4: a picker titled **Who is Speaker 1?** lists `Captain Teasel` and `Doctor Bramble`. After the click that label reads `Captain Teasel`.
- Step 5: the switch on the **Remember voices** row is off.
- Step 6: a second meeting opens with **Notes** selected and its header control reads **Add people**. Click **Transcript** and its lines start with **Speaker 1** and **Speaker 2**.
- Step 7: the **Remember voices** row reads **On**.
- Step 8: a sheet opens with the heading **Review older meetings**, its description and the line **1 meeting to review.**. **Start review** is enabled.
- Step 9: a progress bar and the line **Meeting 1 of 1** show with a **Cancel** button. When the run ends, one row appears whose first line is the title of the second imported meeting and whose second line reads **Speaker 1 may be Captain Teasel** or **Speaker 2 may be Captain Teasel**, beside **Accept** and **Not this person**. **Accept all**, **Undo this review** and the note **Undo also removes names you accepted in this review.** stand under the row.
- Step 10: the row reads **Accepted**. **Undo this review** removes it and the line reads **1 meeting to review.** again, then **Done** closes the sheet.
- Step 11: the sheet reopens on the line **1 meeting to review.**, the run ends with one row, **Accept** marks the row **Accepted** and **Done** closes the sheet.
- Step 12: the row **Undo last review** is visible after the sheet closed and disappears after **Undo**.
- Step 13: the line reads **1 meeting to review.** again.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the sheet offers the one older fixture meeting, the run proposes `Captain Teasel` for a label, **Accept** marks the row **Accepted**, **Undo this review** removes the row and returns the sheet to **1 meeting to review.**, and the second pass stays undoable from the **People** page after its sheet closed.
- FAIL when the sheet reads **No older meetings to review.** while the second import kept its recording or the run ends with **No stored voice matched these meetings.** after the label was named or **Accept** leaves the row undecided or **Undo this review** leaves the row on screen or the sheet shows **The review stopped: a meeting could not be read.** or closing the sheet removes the **Undo last review** row or **Undo** leaves that row on screen or the count does not come back to **1 meeting to review.**

### Failure Triage

1. Check the stored sample: on **People**, `Captain Teasel` shows under **Voices**. A person without a sample gives no row.
2. Check the speech length: the named label and the match need several seconds of that voice. A short line teaches too little to match.
3. Check **Remember voices**: with it **Off** at the first import that meeting keeps no sample, so the sheet counts two meetings and teaches nothing. With it **Off** at the review, the sheet shows the voice memory line in place of the count.
4. Check that both imports are the same file and that both transcripts show **Speaker 1** and **Speaker 2**. Another file brings other voices and no row.
5. Check the count itself: a meeting of yours with a kept recording and no stored voice adds to it. Record `SKIP` in that case.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing, when the sheet shows another number than **1 meeting to review.** or when an import ends with an **Import Failed** alert. Name the blocker.
- Undo: choose your value on the **Remember voices** row. On **People**, open `Captain Teasel` under **Voices**, click **Forget this voice** and confirm **Forget voice**, so the sample the naming kept is gone. Then open each imported meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**. **Undo this review** and the **Undo** row on the page have already removed the names and the stored voices of both passes.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/older-meeting-speaker-review.md`](../../feature-catalog/meetings-library/older-meeting-speaker-review.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-237
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/older-meeting-speaker-review.md`
