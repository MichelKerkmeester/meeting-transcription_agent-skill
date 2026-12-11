---
title: "MUE-241 -- Voice match calibration"
description: "This scenario checks Voice match calibration for MUE-241: two imported fixture meetings give the Calibration card confirmed voice samples from more than one meeting, and the card replays eight naming thresholds over them as right, wrong and unnamed rates with no name."
version: 1.0.0.0
---

# MUE-241 -- Voice match calibration

---

## 1. OVERVIEW

This scenario checks the **Calibration** card on the **People** page. Two imported fixture meetings with named voices give the card confirmed voice samples from more than one meeting. The card then replays eight naming thresholds over those samples and shows how often each one named them right, wrong or not at all. It matters because the rates appear nowhere else. The card must stay a count of samples with no name in it.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded and selected in **Settings** under **Meetings**.
- A fixture audio file of the fixture script exists in a folder you choose and it plays with speech in m4a, mp4, wav or mp3. Part A and part B are read by two different people.
- **Remember voices** is on under **Speaker names** on the **People** page. An import keeps no voice sample while it is off. This scenario changes no setting.
- No meeting is recording and no import, model download or re-transcription is running.

- Feature ID: MUE-241
- Feature Name: Voice match calibration
- Scenario Objective: The Calibration card counts the confirmed samples of two meetings, replays the eight thresholds over them and keeps every name out of the table.
- Exact Prompt: `I want to know how often each voice matching threshold would name my known people right, wrong or not at all.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**.
2. In the panel titled **Import Audio File for Transcription** choose the fixture audio file and click Open.
3. In the meeting that opens, click **Add people**, choose **Add person** and then **Enter a name…**, type `Captain Teasel` and click **Add**.
4. Click the control that shows `Captain Teasel`, choose **Add person** and then **Enter a name…**, type `Doctor Bramble` and click **Add**.
5. Click **Transcript**, click the label **Speaker 1**, choose **Who is this…** and pick `Captain Teasel` in **Search people**.
6. Click the label **Speaker 2**, choose **Who is this…** and pick `Doctor Bramble`.
7. Click **Meetings** in the sidebar, press Command-K and choose **Import audio file…**, then import the same fixture audio file again.
8. In the second meeting click **Transcript**. The automatic pass may already show both names. Open each label, choose **Who is this…** and pick the same person again so this meeting confirms its own samples.
9. Click **People** in the sidebar and scroll to the **Calibration** card.

### Expected Signals

- Step 1: the action panel lists **Import audio file…**.
- Step 2: the panel closes and the imported meeting opens once the transcription finishes.
- Step 3: **Add people** opens a popover headed **People**. **Enter a name…** opens an alert titled **Add person** with a **Name** field and an **Add** button. After **Add** the control reads `Captain Teasel`.
- Step 4: the popover lists `Captain Teasel` first. After **Add** the control shows `Captain Teasel` with `+1` beside it.
- Step 5: the label opens a menu with **Who is this…**. The popover is headed **Who is Speaker 1?** and holds the field **Search people**. After the pick the label reads `Captain Teasel`.
- Step 6: the label **Speaker 2** then reads `Doctor Bramble`.
- Step 7: the panel titled **Import Audio File for Transcription** opens again and a second meeting opens.
- Step 8: after you pick each name on its label, **Voices** on the **People** page shows two samples for each person, because only a pick confirms a sample.
- Step 9: the **Calibration** card counts the confirmed samples and the meetings they come from. That meeting count is at least two. Under the line sits a grid whose columns are **Threshold**, **Right**, **Wrong** and **No name**. The grid holds eight rows from `0.40` to `0.75` in steps of `0.05`. Each rate column shows a whole percentage and one row is drawn in the accent color with the word **Current** beside it. Under the grid the card reads "The row marked Current is the automatic naming threshold. Rates count samples, never names." No name appears anywhere in the card.
- Step 9 columns: **Right** counts the samples named with the person they were taught as, **Wrong** counts the samples named with another person and **No name** counts the samples the replay left unnamed.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Calibration** card shows the sample and meeting counts, the eight threshold rows with the three rate columns, the note under the grid and no name.
- FAIL when after a short wait the card still reads "Calibration needs confirmed voice samples from at least two meetings.", a threshold outside `0.40` to `0.75` appears, a rate is missing or a name appears in the card.

### Failure Triage

1. Check **Remember voices** under **Speaker names** and that it was on while both imports ran, since an import keeps no voice sample with it off.
2. Check under **Voices** on the **People** page that `Captain Teasel` and `Doctor Bramble` each hold a sample from both meetings, since a confirmed label only teaches with about 10 seconds of speech on it.
3. Open the two imported meetings and check that each transcript shows two numbered speaker labels, since **Multiple speakers** and **Unknown speaker** take no name and keep no confirmed sample.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example **Remember voices** is off or no fixture audio file with two voices is ready.
- Undo: open each of the two imported meetings, click the button whose help text reads **More actions**, choose **Delete Meeting** and confirm **Delete**. Deleting a meeting also removes the voice samples it kept. No setting was changed, so nothing has to be put back. A fixture name that still shows under **Voices** afterwards holds samples from an earlier run, so leave it.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/voice-match-calibration.md`](../../feature-catalog/meetings-library/voice-match-calibration.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-241
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/voice-match-calibration.md`
