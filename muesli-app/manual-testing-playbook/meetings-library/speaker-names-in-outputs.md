---
title: "MUE-235 -- Speaker names in exports, summaries and chat"
description: "This scenario checks Speaker names in exports, summaries and chat for MUE-235: a name applied to a speaker label of an imported meeting stands in for that label in the copied text, the exported transcript, the new summary and a chat source."
version: 1.0.0.0
---

# MUE-235 -- Speaker names in exports, summaries and chat

---

## 1. OVERVIEW

This scenario names the two voices of a fixture meeting that came from an audio file, then reads the same meeting in four places. The copied text, the exported transcript, the summary and a chat source must all show the applied name where the transcript would show a label. It matters because the saved transcript keeps its labels, so a reader that does not resolve them leaves the user with **Speaker 1**.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, network-backend, api-key

Preconditions:
- Muesli is installed and open.
- A meeting transcription model is downloaded in **Models**.
- **Remember voices** in **Settings** under **Meetings** is **On**, so the voice of each label becomes a sample for the person. Note your value first.
- A fixture audio file of the fixture script exists in a folder you choose. Part A is read by one person and part B by another. The file plays with speech.
- A finished meeting made from that file is in **Meetings**. Its bubbles read **Speaker 1** and **Speaker 2** and no name. Press Command-K and choose **Import audio file…** if the library has none.
- That meeting lists `Captain Teasel` and `Doctor Bramble`. Add a missing one with **Edit people…** (Shift-Command-P) on the meeting page, then **Add person** and **Enter a name…**, then click **Add** in the alert that opens.
- **Summary backend** in **Settings** under **Meeting Summaries** is set to a provider that answers and its key is saved. Meeting chat uses the same model.

- Feature ID: MUE-235
- Feature Name: Speaker names in exports, summaries and chat
- Scenario Objective: A name applied to a speaker label stands in for that label in the copied text, the exported transcript, the summary and a chat source.
- Exact Prompt: `I want the people in this meeting to show by name in everything I read, not as Speaker 1 and Speaker 2.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar and open the imported fixture meeting on **Transcript**.
2. Click the **Speaker 1** label above a bubble, choose **Who is this…**, then click `Captain Teasel` in the list.
3. Click the **Speaker 2** label above another bubble, choose **Who is this…**, then click `Doctor Bramble` in the list.
4. Click an empty part of the page and press Return, which the bar names **Copy transcript**, then open TextEdit and paste into a new document.
5. Press Command-E, choose **Export transcript**, set **Format:** to **Markdown** and click Save.
6. Press Command-K, choose **Regenerate with…** and then the item that begins **Use Settings**.
7. Click **Notes** and read the summary that replaced the earlier notes.
8. Click **Chat** in the sidebar, click the button whose help text reads **Attach a meeting with @** and click the row of the fixture meeting in the list.
9. Type `What did the two speakers agree on?` and press Return.
10. Open the source list under the answer and read a passage preview.

### Expected Signals

- Step 1: **Transcript** is the selected segment and the pane holds a stack of bubbles. Each bubble carries a small line above it with a speaker label and a time, and those labels read **Speaker 1** and **Speaker 2**.
- Step 2: the label opens a menu. The popover it opens is headed **Who is Speaker 1?**, its field reads **Search people** and the list under it holds `Captain Teasel`. After the click the popover closes and the line above that bubble reads `Captain Teasel`.
- Step 3: the same happens for **Who is Speaker 2?**. Every named bubble shows `Captain Teasel` or `Doctor Bramble` and no named bubble shows a numbered label. A bubble whose label is **Multiple speakers** or **Unknown speaker** keeps that label.
- Step 4: the new document holds the meeting title as a heading, then a line for the date, the duration and the word count, then the transcript. Every spoken line replaces its numbered label with `Captain Teasel:` or `Doctor Bramble:`, after the time when the line carries one, and no line still reads **Speaker 1** or **Speaker 2** there.
- Step 5: a save panel opens with a name built from the meeting title and the word `transcript`. Its **Format:** menu offers **PDF** and **Markdown**. After Save the file opens in a window of its own with the heading `## Raw Transcript` and the two names where the spoken lines carried a label.
- Step 6: the **Regenerate with…** page lists the summary provider and choosing an item starts the run. A small spinner then sits in the meeting header.
- Step 7: the spinner is gone and **Notes** shows a written summary that calls the two people `Captain Teasel` and `Doctor Bramble`. The title at the top of the meeting may read differently.
- Step 8: a chip with the title of the fixture meeting sits above the field of the composer.
- Step 9: the question appears in the conversation and an answer arrives below it. Below the answer sits a collapsed source list with a heading that counts the fixture meeting and its passages, for example **1 meeting · 3 passages**.
- Step 10: the list opens with a row per passage. A preview of a transcript passage reads `Captain Teasel:` or `Doctor Bramble:` where the passage carried a label, and no preview shows a numbered speaker label.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when every reader shows `Captain Teasel` and `Doctor Bramble` where a spoken line carried a numbered label, so none of them left a number in place of a name.
- FAIL when the copied text or the exported file still shows **Speaker 1** or **Speaker 2** where a name was applied, or when every passage in the source list still shows a numbered label. The summary and the answer are model text and the source list holds only the passages the answer cited, so repeat the run once before failing on their wording.

### Failure Triage

1. Click **Transcript** and read the line above each bubble, since a name that is not on the label cannot reach a reader.
2. The summary and the answer are written by a model, so their wording follows the text they read. If one leaves a speaker unnamed, read the bubble labels and press Command-R once more before you judge that step.
3. Open a person in **People** and read the line under the name, since a sample is kept only with **Remember voices** set to **On** and a label with at least ten seconds of speech. A person without a sample still carries a name you confirmed by hand.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no imported meeting shows two numbered speakers.
- Undo: click **People** in the sidebar, open `Captain Teasel`, click **Forget this voice** and confirm **Forget voice**, and do the same for `Doctor Bramble`. Then open each fixture meeting made from that audio file, press Command-K, choose **Delete meeting…** and confirm **Delete**. Set **Remember voices** back to your value.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/speaker-names-in-outputs.md`](../../feature-catalog/meetings-library/speaker-names-in-outputs.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-235
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/speaker-names-in-outputs.md`
