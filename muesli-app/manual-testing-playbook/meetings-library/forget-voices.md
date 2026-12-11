---
title: "MUE-240 -- Forget stored voices"
description: "This scenario checks Forget stored voices for MUE-240: the People page forgets the stored voice of one fixture person, the labels the app named by voice lose that name and the name you confirmed stays."
version: 1.0.0.0
---

# MUE-240 -- Forget stored voices

---

## 1. OVERVIEW

This scenario checks the two forget controls on the **People** page. It imports the fixture audio file again so the app names the two fixture voices by itself, opens the voice samples of `Captain Teasel` and forgets them, then reads what the forget did to that person, to the labels the app named by voice and to the name the runner confirmed by hand. It also opens the **Forget all voices** confirmation and cancels it. It matters because a stored voice is personal data that must leave the Mac while the names a user stated stay.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is open.
- **Remember voices** and **Name speakers automatically** are on under **Speaker names** on the **People** page. Both start on. A voice is kept and matched only while they are on, so note your values first.
- A fixture audio file of the fixture script exists in a folder you choose and it plays with speech. Part A and part B are read by two different people and each part holds at least 10 seconds of speech.
- **Meetings** holds an earlier import of that fixture audio file whose two labels were named with **Who is this…**: `Captain Teasel` on the label of part A and `Doctor Bramble` on the label of part B. **People** lists both under **Voices**. Press Command-K and choose **Import audio file…** to import the file, and name its two labels first if the library has no such import. Add both people from the person button in the meeting header, which reads **Add people** until the first person is attached and then reads that person's name.
- A meeting transcription model is downloaded and selected in Settings.

- Feature ID: MUE-240
- Feature Name: Forget stored voices
- Scenario Objective: Forgetting one fixture person's voice takes that person out of **Voices**, takes the name the app set by voice off its label and leaves the confirmed name in place, while the cancelled **Forget all voices** confirmation changes nothing.
- Exact Prompt: `I want muesli to forget the voice it keeps for one of the people in my meetings, and I want to read what clearing every voice would remove before I decide.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**.
2. In the panel titled **Import Audio File for Transcription**, choose the fixture audio file and click Open.
3. Wait for the new meeting to open, click **Transcript** and read the speaker labels.
4. Click **People** in the sidebar.
5. Click **Forget all voices** at the bottom of the page and read the dialog, then click **Cancel**.
6. Click the `Captain Teasel` row.
7. Click **Forget this voice**, read the dialog and click **Forget voice**.
8. Read the page after it returns to the lists.
9. Click **Meetings** in the sidebar, double click the row of the meeting imported at step 2 and click **Transcript**.
10. Double click the row of the earlier fixture import from the preconditions, click **Transcript** and read the speaker label on the first bubble.

### Expected Signals

- Step 1: the action panel lists **Import audio file…**.
- Step 2: the panel closes and the **Meetings** page shows a **Preparing transcription** banner.
- Step 3: every transcript line carries a speaker label, the lines of part A carry `Captain Teasel`, the lines of part B carry `Doctor Bramble` and both labels show a waveform mark whose help text reads **Named from a stored voice**.
- Step 4: the page header reads **People** and the **Voices** section lists `Captain Teasel` and `Doctor Bramble` with a count of samples each. **Forget all voices** sits at the bottom of the page.
- Step 5: the dialog is titled **Forget all voices?** and holds **Forget all voices**, **Cancel** and the message "Deletes every stored voice sample, automatic speaker name and rejection on this Mac. Names you confirmed, meetings, people and transcripts stay." After **Cancel** both people are still listed.
- Step 6: the page shows `Captain Teasel` as a heading with a line that counts the samples. One row per sample shows its meeting title and a second line with the speaker label and the length of speech. **Forget this voice** sits below the rows.
- Step 7: the dialog is titled **Forget the voice of Captain Teasel?** and holds **Forget voice**, **Cancel** and the message "Deletes every stored voice sample of this person and the automatic speaker names and rejections that came with them. Names you confirmed and transcripts stay as they are." The dialog then closes.
- Step 8: the page returns to its lists. **Voices** no longer lists `Captain Teasel`. `Doctor Bramble` stays in the list and **Forget all voices** sits at the bottom of the page again.
- Step 9: the label on the lines of part A reads its plain number again, **Speaker 1** or **Speaker 2**, while the label on the lines of part B still reads `Doctor Bramble`.
- Step 10: the label on the first bubble still reads `Captain Teasel`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when both dialogs show the text above and the cancelled **Forget all voices?** dialog changes nothing. **Forget voice** then takes `Captain Teasel` out of **Voices** and the name the app set by voice off its label, while the confirmed name in the earlier import stays.
- FAIL when a dialog shows other text, a cancelled dialog changes the page, **Voices** still lists `Captain Teasel` after **Forget voice**, the label the app named by voice keeps that name or the confirmed name in the earlier import is gone.

### Failure Triage

1. Check that **Remember voices** and **Name speakers automatically** are on, then open **People** and check that each fixture person holds a sample whose second line shows at least 10 seconds of speech, since a confirmed sample teaches a voice only from that length.
2. If only one label of the import took a name, check that part A and part B were read by two different people and that each part holds at least 3 seconds of speech, since a shorter label is never matched.
3. If the label of the forgotten voice keeps its name, check whether that name was set with **Who is this…** in that meeting, since a name you confirmed stays by design. If the page shows **That voice could not be forgotten.**, the delete did not land and the samples and the names are as they were.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no fixture audio file with two readers, no earlier fixture import that names both people or an import whose transcript carries no speaker labels.
- Undo: set **Remember voices** and **Name speakers automatically** back to the values you noted. The sample of `Captain Teasel` that **Forget voice** deleted cannot come back, so remove the fixture meetings instead: open the meeting imported at step 2, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**, then do the same for the earlier fixture import and check that **People** lists no fixture voice.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/forget-voices.md`](../../feature-catalog/meetings-library/forget-voices.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-240
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/forget-voices.md`
