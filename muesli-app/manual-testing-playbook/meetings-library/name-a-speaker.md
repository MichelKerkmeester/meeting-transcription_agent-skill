---
title: "MUE-233 -- Name a speaker"
description: "This scenario checks Name a speaker for MUE-233: a numbered speaker label of a transcript works as a menu that names the person who spoke and takes the name back again."
version: 1.0.0.0
---

# MUE-233 -- Name a speaker

---

## 1. OVERVIEW

This scenario checks the speaker label of a transcript line as a menu. It names a numbered label after a fixture person, reads the name on the line and takes the name back. It matters because a transcript of two voices is only useful when the reader can say who spoke. A chosen name must also never change the words that were said.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- The **Final transcript** row in the **Transcription** section of **Settings** under **Meetings** names a downloaded meeting model.
- **Remember voices** is **On** in **Settings** under **Meetings**. A name still applies with the switch off, but then no voice sample is kept. Note your value first.
- A fixture audio file of the fixture script exists in a folder you choose, with part A read by one person and part B read by a different person, so the import finds two voices. A file read by one person gives a transcript without numbered labels.
- The library holds one completed meeting imported from that file. If the library has none, press Command-K and choose **Import audio file…** to import it.
- `Captain Teasel` and `Doctor Bramble` exist as people of a meeting. Add the first with the person control in the meeting header, which reads **Add people** while the meeting has none, then **Add person**, then **Enter a name…**, then type the name in **Name** and click **Add**. The control then shows that name, so add the second with the same control and the same items.
- The label **Speaker 1** of that meeting holds no name. Click it, then **Clear name**, if it already reads a name.
- No meeting is recording and no model download is running.

- Feature ID: MUE-233
- Feature Name: Name a speaker
- Scenario Objective: A numbered transcript label takes the fixture person's name from the picker and returns to **Speaker 1** after **Clear name**.
- Exact Prompt: `I want to name the speaker on a transcript line so I can read who said it, then take the name back.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar and open the meeting imported from the fixture audio file.
2. Click **Transcript** and read the labels above the lines.
3. Click the **Speaker 1** label on one of those lines.
4. Click **Who is this…**.
5. Type `Teasel` in **Search people**.
6. Click `Captain Teasel`.
7. Read the label on that line.
8. Click the label again.
9. Click **Clear name**.
10. Click the **Speaker 1** label again, then **Who is this…**, and type `Quillan Voss` in **Search people**.
11. Read the list, then press Return.
12. Read the label on that line.
13. Click the label, then **Clear name**.
14. Click the label, then **Who is this…**, and type `captain teasel`.
15. Read the list, then click **Cancel**.

### Expected Signals

- Step 2: every line shows a time and a speaker label. The labels include **Speaker 1** and **Speaker 2**.
- Step 3: a menu opens with **Who is this…** as its only item.
- Step 4: a popover headed **Who is Speaker 1?** opens. It holds a **Search people** field, a list that includes the fixture people and a **Cancel** button.
- Step 5: the list narrows to `Captain Teasel`.
- Step 6: the popover closes and the label on that line reads `Captain Teasel`.
- Step 7: the line still holds the words of the fixture script and no name inside them.
- Step 8: the menu holds **Who is this…**, then a separator, then **Not Captain Teasel** and **Clear name**.
- Step 9: the label reads **Speaker 1** again and the words stay.
- Step 10: once the list has been read, a single highlighted row `Add "Quillan Voss"` stands where the line "No one matches that search." would be, and the popover keeps its height.
- Step 11: the popover closes.
- Step 12: the label reads `Quillan Voss`, and the **People** popover of the meeting header lists that name.
- Step 13: the label reads **Speaker 1** again.
- Step 14: the list shows `Captain Teasel` and no `Add` row, because that name exists.
- Step 15: the popover closes and the label is unchanged.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the label takes `Captain Teasel` from **Who is this…** and reads **Speaker 1** again after **Clear name**, with the words of the line unchanged, and when the `Add "Quillan Voss"` row names the label after a new person and is absent for a name that exists.
- FAIL when the label carries no menu, the search lists nobody, the label keeps the name after **Clear name**, the words of the line change, the `Add` row shows for an existing name or for text such as `Speaker 2`, or the row closes the popover without naming the label.

### Failure Triage

1. If no line reads **Speaker 1**, the import found one voice or could not place the turns. Check that part A and part B are read by two different people with a short pause between them, that the selected meeting model times its words and that the meeting is completed.
2. If the label shows no menu, leave transcript editing first. The labels are menus only in the read view.
3. If the picker lists nobody, click **Add people** in the meeting header and check the **People** popover for both fixture names.
4. If the label already reads a name with a waveform whose help reads **Named from a stored voice**, a stored voice applied it. Check that **Remember voices** is **On**, that the label holds enough speech and that the person holds a sample on **People**. Then click **Clear name** and run the steps again.
5. If **That change could not be saved.** shows above the transcript, the write failed and the label keeps the name the store has.
6. If the `Add` row does not show for `Quillan Voss`, wait a second for the list to finish reading, then check that no person of that name exists. If the row shows **Someone already has that name.** after a click, a person of that name was added in the meantime and the popover stays open.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded or the imported meeting carries no numbered speaker label.
- Undo: on each transcript line that holds a name, click the label, then **Clear name**, which also stops the stored voice of that label from naming the person. Remove `Quillan Voss` from the people of the meeting with the person control in the meeting header. Delete the fixture meeting with the button whose help text reads **More actions**, then **Delete Meeting**, then **Delete**, which takes the meeting's stored voices with it. Set **Remember voices** back to your value.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/name-a-speaker.md`](../../feature-catalog/meetings-library/name-a-speaker.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-233
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/name-a-speaker.md`
