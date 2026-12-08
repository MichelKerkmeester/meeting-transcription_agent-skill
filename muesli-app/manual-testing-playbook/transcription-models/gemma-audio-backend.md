---
title: "MUE-032 -- Gemma audio backend"
description: "This scenario checks Gemma audio backend for MUE-032: a Gemma 4 dictation model turns a spoken line into a saved dictation on this Mac."
version: 1.0.0.0
---

# MUE-032 -- Gemma audio backend

---

## 1. OVERVIEW

This scenario checks that a Gemma 4 model transcribes a short spoken line on this Mac and that the app keeps the model the user picked in the **Dictation model** row. Gemma 4 is a research preview, so the wording of the result can be poor. The scenario asks for a saved dictation, not for exact words.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is open on macOS 15 or later.
- **Provider** in **Settings** → **Dictations** → **Speech Recognition** is **Local**.
- The **Gemma 4 E2B** model is downloaded and no download is running.
- Gemma 4 is not the selected cleanup backend.
- The dictation model is another downloaded local model and not a Gemma 4 model, so the card offers **Set Active** and the run can end with that model again.
- Microphone access, Accessibility and Input Monitoring are granted to muesli in macOS Privacy and Security.
- The fixture script is at hand to read one line aloud.

- Feature ID: MUE-032
- Feature Name: Gemma audio backend
- Scenario Objective: A downloaded Gemma 4 model becomes the dictation model and one spoken line of the fixture script is saved as text on **Dictations**.
- Exact Prompt: `I want to dictate with a Gemma 4 model that runs on my Mac and keep the result in my dictations.`

### Exact Command Sequence

1. Open **Settings**, choose **Dictations** and note the value in the **Dictation model** row.
2. Open **Models** and keep the **Dictation** category selected.
3. Click **Experimental** to open the group and find the **Gemma 4 E2B** card.
4. Click **Set Active** on that card.
5. Open **Settings**, choose **Dictations** and read the **Dictation model** row.
6. Open **Shortcuts** and note the shortcut in the **Dictation** card and the line under it.
7. In TextEdit, start a dictation with that shortcut, read the first line of the fixture script aloud, then stop the dictation as the line on **Shortcuts** says.
8. Open **Dictations** and look at the newest row.

### Expected Signals

- Step 3: the **Gemma 4 E2B** card shows **Downloaded** and offers the button **Set Active**.
- Step 4: the **Gemma 4 E2B** card shows **Active**.
- Step 5: the **Dictation model** row names `Gemma 4 E2B`.
- Step 8: the newest row on **Dictations** holds a new dictation with text.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card shows **Active**, the **Dictation model** row names `Gemma 4 E2B` and a dictation made with it adds a row with text on **Dictations**.
- FAIL when the card never shows **Active** or the **Dictation model** row names another model or the dictation ends with the alert **Dictation failed. Your recording is saved.** or adds no row with text on **Dictations**.

### Failure Triage

1. Read the note under **Dictation model**. It says **Gemma 4 dictation is unavailable while Gemma 4 is the cleanup backend.** when Gemma 4 is also the cleanup backend. Choose another cleanup backend and try again.
2. Check the macOS version. Before macOS 15 the **Experimental** group does not list the **Gemma 4 E2B** card at all.
3. Open **Dictations** and check whether **Recordings to recover** lists the attempt before you record FAIL.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Gemma 4 model is not downloaded and its download cannot finish in this run.
- Undo: in **Settings**, choose **Dictations** and pick the model you noted in step 1 in the **Dictation model** row. On **Dictations**, hover the row you added, click the trash button whose help text reads **Delete dictation** and confirm with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/gemma-audio-backend.md`](../../feature-catalog/transcription-models/gemma-audio-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-032
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/gemma-audio-backend.md`
