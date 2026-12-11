---
title: "MUE-238 -- People page"
description: "This scenario checks People page for MUE-238: the page lists the voice this Mac remembers for the fixture person, keeps the same speaker name switch as Settings and keeps the stored voices when the forget dialog is cancelled."
version: 1.0.0.0
---

# MUE-238 -- People page

---

## 1. OVERVIEW

This scenario checks the **People** page of the sidebar. It reads the three switches that name speakers, follows one switch into **Settings** and back, opens the voice of the fixture person and cancels the dialog that would forget every voice. It matters because this page is where a person sees which voices the Mac keeps and which switches decide that.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded, so an import can run.
- The fixture audio file of the fixture script exists in a folder you choose. One person reads part A and another person reads part B, so the file holds two voices.
- **Remember voices** and **Name speakers automatically** are on while you import that file. Both switches sit in **Settings** under **Meetings**, in **Transcription**. Note their values first.
- Press Command-K and choose **Import audio file…** to import that file. The new meeting is completed. Open it and click **Transcript**, where the two voices appear as `Speaker 1` and `Speaker 2`.
- That meeting lists `Captain Teasel`. Add it with **Add people** in the meeting header, then **Add person**, **Enter a name…**, type `Captain Teasel` and click **Add**, if it is missing.
- `Speaker 1` carries the name `Captain Teasel`. With **Transcript** open, click the `Speaker 1` label above a transcript line, choose **Who is this…**, type `Teasel` in **Search people** and click `Captain Teasel`, if it does not.
- That meeting is the only meeting on this Mac that names a voice.

- Feature ID: MUE-238
- Feature Name: People page
- Scenario Objective: The page lists the fixture person with one stored voice, its switch shows the same value as the switch in Settings and a cancelled forget dialog leaves the voices in place.
- Exact Prompt: `Show me the voices this Mac remembers and check that the speaker name switches here are the same ones as in Settings.`

### Exact Command Sequence

1. Click **People** in the sidebar.
2. Click the chevron on the **Meetings** sidebar row so its folder list is closed, then read the rows above and below **People**.
3. Read the **Speaker names** section.
4. Click the switch on the **Name speakers automatically** row to turn it off.
5. Click **Settings** in the sidebar, click **Meetings** at the top of the page and read the **Transcription** section.
6. Click **People** in the sidebar and click the switch on the **Name speakers automatically** row to turn it back on.
7. Read the **Voices**, **Unnamed voices**, **Older meetings** and **Calibration** sections.
8. Click the `Captain Teasel` row under **Voices**.
9. Click **People** above the name, then click **Forget all voices** and click **Cancel** in the dialog.

### Expected Signals

- Step 1: the page title reads **People** above the note `Voices this Mac remembers, so speakers in your meetings can be named.`
- Step 2: with the default order the row directly above **People** reads **Meetings** and the row directly below reads **Chat**. With a sidebar order saved before this page existed, **People** sits at the end.
- Step 3: three rows read **Remember voices**, **Name speakers automatically** and **Show live speaker names**, each with a switch and a one line description such as `Keeps one voice sample per speaker on this Mac to recognize people later.`
- Step 4: the switch on the **Name speakers automatically** row moves to off and no alert appears.
- Step 5: the **Name speakers automatically** row in the **Transcription** section shows its switch off.
- Step 6: the **Name speakers automatically** row on **People** shows its switch on again.
- Step 7: **Voices** lists `Captain Teasel` with **Last heard** and a date under the name and **1 voice sample** at the right edge of the row. **Unnamed voices** says **Name a voice from its speaker label in the meeting.** and lists the fixture meeting with `Speaker 2` and an **Open meeting** button. **Older meetings** shows **Review older meetings** with a **Review…** button. **Calibration** shows **Calibration needs confirmed voice samples from at least two meetings.**
- Step 8: the page shows `Captain Teasel` as a heading with **1 voice sample** under it and one row that names the fixture meeting title and holds a line with `Speaker 1`, a length of speech and a date. The row offers a play button whose help text reads **Play sample** and a trash button whose help text reads **Delete this sample**. Below the row sits **Forget this voice**.
- Step 9: a dialog titled **Forget all voices?** opens with a **Forget all voices** button and a **Cancel** button. After **Cancel** the page still lists `Captain Teasel` under **Voices**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the page lists `Captain Teasel` with one stored voice, **Cancel** on **Forget all voices?** leaves that row in place and the **Name speakers automatically** switch shows the same value here and in **Settings**.
- FAIL when the sidebar has no **People** row, a section above is missing, the switch here and in **Settings** disagree, the person row opens no sample or **Cancel** empties the voice list.

### Failure Triage

1. Check that the `Speaker 1` label in the fixture meeting reads `Captain Teasel`. A stored voice comes only from a named label, so a label that still reads `Speaker 1` leaves the person without a sample.
2. Check that **Remember voices** is on now and was on during the import, since voice memory off stores no sample. Turn it on in **Settings** under **Meetings**, in **Transcription**.
3. Check the speech behind `Speaker 1`. A label with a few seconds of speech makes a weak sample, so read part A again at a normal pace, import the file once more and name `Speaker 1` in the new meeting.
4. If the page ends with **Voices could not be loaded.**, quit and reopen muesli and open **People** again. If the switches disagree, open **Settings** and **Meetings** once to read the saved value there.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting on this Mac names a voice.
- Undo: click the chevron on the **Meetings** sidebar row to reopen its folder list. Open the fixture meeting, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**, which removes its voice samples. Set **Remember voices** and **Name speakers automatically** back to your noted values.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/people-page.md`](../../feature-catalog/meetings-library/people-page.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-238
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/people-page.md`
