---
title: "MUE-027 -- Nemotron streaming backend"
description: "This scenario checks Nemotron streaming backend for MUE-027: the Nemotron card sets the live caption model and its language choice reaches Settings"
version: 1.0.0.0
---

# MUE-027 -- Nemotron streaming backend

---

## 1. OVERVIEW

This scenario checks the **Nemotron 3.5 Multilingual** card under **Live Meetings**, the **Language** menu it carries and the single live and final transcript that the card switches on. It then runs the fixture audio file through the same backend from the command line, because a full meeting capture does not fit this short run. Live captions inside a running meeting are therefore not covered here.

---

## 2. SCENARIO CONTRACT

Needs: model-download, recording

Preconditions:
- Muesli is installed and open.
- macOS is version 15 or later.
- The **Nemotron 3.5 Multilingual** card in **Models**, **Live Meetings** is downloaded.
- A fixture audio file of the fixture script is saved in a folder you choose.
- The command line tool is available as the root playbook describes.
- Note the **Live transcript model** value in **Settings**, **Meetings** before step 1, so Undo can put it back.

- Feature ID: MUE-027
- Feature Name: Nemotron streaming backend
- Scenario Objective: **Set Active** makes Nemotron the live caption model in **English**, Settings reports one model for live and final text and the command returns a transcript.
- Exact Prompt: `I want the live meeting text to use Nemotron in English and I want to see what it writes for a recorded file.`

### Exact Command Sequence

1. Open **Models** in the sidebar and choose **Live Meetings**.
2. Find the **Nemotron 3.5 Multilingual** card, open its **Language** menu and choose **English**.
3. Click **Set Active** on the same card if the card does not already show **Active**.
4. Open **Settings**, choose **Meetings** and read the rows under **Transcription**.
5. Run `muesli-cli transcribe <fixture audio file> --model nemotron35 --format json`.

### Expected Signals

- Step 2: the **Language** menu shows **English**.
- Step 3: an **Active** badge appears next to **Nemotron 3.5 Multilingual**.
- Step 4: **Live transcript model** carries the line **Creates the live and final transcript.**, **Final transcript** shows the model name as plain text instead of a menu and the **Language** row beneath it shows **English**.
- Step 5: the command exits with status 0 and its JSON holds `"model": "nemotron35"` and a `transcript` with words.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card becomes the active live model, Settings reports one model for the live and final text in **English** and the command returns a non-empty transcript.
- FAIL when **Set Active** leaves the card without the **Active** badge, Settings still reads **Shows completed transcript segments only.**, the **Language** choice is lost or the command reports another model name or an empty transcript.

### Failure Triage

1. Leave **Models** and return to **Live Meetings**, then check the card still shows **Active**.
2. Choose another language on the card and check the **Language** row in **Settings**, **Meetings** follows it.
3. Run the same command again and read its `warnings` list before judging the exit status.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Nemotron model is downloaded, so the card offers only **Download**.
- Undo: set **Live transcript model** back to the value you noted before step 1, set the **Language** row back to the value the card showed before step 2, then delete the fixture audio file when your run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/nemotron-backend.md`](../../feature-catalog/transcription-models/nemotron-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-027
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/nemotron-backend.md`
