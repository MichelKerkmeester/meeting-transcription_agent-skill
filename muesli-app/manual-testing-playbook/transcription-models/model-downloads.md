---
title: "MUE-021 -- Model downloads"
description: "This scenario checks Model downloads for MUE-021: a Whisper variant shows live progress, pauses and resumes, then shows the downloaded badge."
version: 1.0.0.0
---

# MUE-021 -- Model downloads

---

## 1. OVERVIEW

This scenario checks the progress a model card reports while its files arrive. It starts one Whisper download, stops it with the pause button, starts it again from the same place and reads the finished state. The progress line, the pause and the resume are the parts a person can see on screen.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- No model download and no model delete is running.
- Whisper Medium English is not downloaded on this Mac.
- The Mac has a working internet connection and about 1.5 GB of free disk space.

- Feature ID: MUE-021
- Feature Name: Model downloads
- Scenario Objective: A model download reports its progress, stops on the pause button, continues from the same place and ends with the downloaded badge.
- Exact Prompt: `I want to download a Whisper model and watch the progress, pause it once and let it finish.`

### Exact Command Sequence

1. Click **Models** in the sidebar and click **Dictation**.
2. Open the **Variant** menu on the **Whisper** card and choose **Whisper Medium English**.
3. Click **Download** and watch the card.
4. Click **Pause** while the bar is still moving.
5. Wait until the card stops reporting progress.
6. Click **Download** again and leave the Mac idle until the card changes.
7. Read the badge and the buttons on the **Whisper** card.

### Expected Signals

- Step 3: a progress bar appears under the **Whisper** card, the button reads **Pause** and a line starts with **Downloading** and names a file. A second line shows the size moved, the total and the speed.
- Step 4: the button stops reading **Pause** and reads **Download** a moment later.
- Step 5: the bar stops moving and a line on the card reports the paused download.
- Step 6: the bar moves again and the **Downloading** line comes back.
- Step 7: the badge reads **Downloaded**, the button reads **Set Active** and the progress line is gone.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the download shows live progress, stops on **Pause**, continues when **Download** is pressed again and ends with the **Downloaded** badge.
- FAIL when no progress appears. It also fails when **Pause** leaves the transfer running or the card never leaves its progress state.

### Failure Triage

1. Check the Mac's network connection and that no other model is downloading.
2. Open **Models** again and read any failure line on the **Whisper** card.
3. Press **Download** once more and check whether the bar moves within a minute.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Mac has no internet connection or too little free disk space.
- Undo: on the **Whisper** card with **Whisper Medium English** chosen, click the trash button and confirm **Delete** so the files this run downloaded are removed again.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/model-downloads.md`](../../feature-catalog/transcription-models/model-downloads.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-021
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/model-downloads.md`
