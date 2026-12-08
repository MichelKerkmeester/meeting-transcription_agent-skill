---
title: "MUE-025 -- Qwen3 ASR backend"
description: "This scenario checks Qwen3 ASR backend for MUE-025: the experimental Qwen3 ASR model installs from its card, is set active with automatic language detection and transcribes the fixture audio file."
version: 1.0.0.0
---

# MUE-025 -- Qwen3 ASR backend

---

## 1. OVERVIEW

This scenario checks the Qwen3 ASR card that hides inside the **Experimental** section of **Models**. It opens that section, installs the model, sets it active with automatic language detection and runs it over the fixture audio file. The card, the language menu and the returned transcript are the parts a person can see.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download

Preconditions:
- Muesli is installed and open on macOS 15 or later.
- Parakeet Unified is the active dictation model and it is downloaded.
- The **Qwen3 ASR** card in **Experimental** shows **Download**.
- The **Language** menu on that card shows **Auto-detect**.
- The fixture audio file is recorded and saved in your home folder as `fixture-audio.m4a`.
- The Mac has a working internet connection and about 1.3 GB of free disk space.
- No meeting retranscription and no dictation is running.

- Feature ID: MUE-025
- Feature Name: Qwen3 ASR backend
- Scenario Objective: The **Qwen3 ASR** card installs the model, sets it active with **Auto-detect** and the installed model returns a transcript of the fixture audio file.
- Exact Prompt: `I want to try the experimental Qwen model, make it my dictation model and check that it transcribes my audio file.`

### Exact Command Sequence

1. Click **Models** in the sidebar and click **Dictation**.
2. Scroll to **Experimental** and click its heading.
3. Open the **Language** menu on the **Qwen3 ASR** card, read its entries and close it.
4. Click **Download** and wait until the badge changes.
5. Click **Set Active**.
6. Run `muesli-cli transcribe ~/fixture-audio.m4a --model qwen3-asr --format json`.

### Expected Signals

- Step 2: the section opens with the **Early access** mark and shows the **Qwen3 ASR** card.
- Step 3: the menu lists **Auto-detect** as the current choice, next to the languages the model offers.
- Step 4: a progress bar runs under the card and the badge then reads **Downloaded**. The first run can take about half a minute before the card changes.
- Step 5: the badge reads **Active** and the **Set Active** button is gone.
- Step 6: the command exits with status 0 and its JSON shows `"model" : "qwen3-asr"` with a transcript that holds words from the script.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card installs the model, shows it as **Active** with **Auto-detect** and the command returns a transcript through `qwen3-asr`.
- FAIL when the section stays closed or the model cannot be set active. It also fails when the command returns an error or an empty transcript.

### Failure Triage

1. Check that **Language** still reads **Auto-detect** and the badge reads **Active**.
2. Play the fixture audio file and check that it holds audible speech.
3. Run the command again and read the message under `error` in its JSON.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Mac runs a macOS older than 15, so the **Qwen3 ASR** card never shows.
- Undo: choose **Parakeet Unified** in **Variant** of the **Parakeet Family** card and click **Set Active**, then open **Experimental**, click the trash button on the **Qwen3 ASR** card and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/qwen3-backend.md`](../../feature-catalog/transcription-models/qwen3-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-025
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/qwen3-backend.md`
