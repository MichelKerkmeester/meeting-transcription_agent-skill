---
title: "MUE-033 -- OpenAI dictation backend"
description: "This scenario checks OpenAI dictation backend for MUE-033: a dictation is sent to OpenAI and the returned transcript is saved."
version: 1.0.0.0
---

# MUE-033 -- OpenAI dictation backend

---

## 1. OVERVIEW

This scenario checks that the app offers OpenAI as the dictation provider, that the saved key opens a session and that a dictation made this way saves text. It matters because the audio leaves the Mac on this path, so the key, the model and the connection row are the user's only controls. When the hosted call fails, a local model can still produce the text, so the connection row is the clearest signal.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend, api-key, model-download, permission

Preconditions:
- Muesli is open and the Mac is online.
- An OpenAI API key is held. Never copy the key itself into the report.
- A local dictation model is downloaded, to act as the fallback.
- Microphone access, Accessibility and Input Monitoring are granted to muesli in macOS Privacy and Security.
- The fixture script is at hand to read one line aloud.

- Feature ID: MUE-033
- Feature Name: OpenAI dictation backend
- Scenario Objective: With OpenAI as the provider and a key saved, the connection test succeeds and one spoken line of the fixture script is saved as a dictation.
- Exact Prompt: `I want to dictate with my OpenAI key and see the transcript come back from OpenAI.`

### Exact Command Sequence

1. Open **Settings**, choose **Dictations** and note the value in the **Provider** row.
2. In **Provider**, choose **OpenAI**.
3. Click the **API Key** field, paste your OpenAI key and press Return.
4. Open **Model** and read the list it offers.
5. Click **Test connection** in the **Connection** row and wait for the row to change.
6. Open **Shortcuts** and note the shortcut in the **Dictation** card and the line under it.
7. In TextEdit, start a dictation with that shortcut, read the first line of the fixture script aloud, then stop the dictation as the line on **Shortcuts** says.
8. Open **Dictations** and look at the newest row.

### Expected Signals

- Step 2: an **API Key** row appears under **Provider** with the placeholder `sk-...`. The local model row is retitled **Fallback model**.
- Step 3: a **Model** row and a **Connection** row appear. The **Fallback model** description says the local model is used if OpenAI transcription fails.
- Step 4: the list holds `gpt-live-transcribe` and `gpt-transcribe`.
- Step 5: the row shows **Testing…** and then **Connected**.
- Step 8: the newest row on **Dictations** holds a transcript of the line you read.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Model** and **Connection** rows appear after the key is saved, **Test connection** ends with **Connected** and the newest row on **Dictations** holds a transcript of the line you read.
- FAIL when the rows never appear or **Test connection** ends with **Failed** or a dictation with **OpenAI** as the provider saves no text on **Dictations**.

### Failure Triage

1. Read the note under **Connection** after a failure. A rejected or expired key is the usual cause. Check **Provider** still reads **OpenAI**.
2. Read the local model row. When no local model is installed it reads **No compatible model installed**, so nothing can stand in for OpenAI.
3. Open **Dictations** and check whether **Recordings to recover** lists the attempt before you record FAIL.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no OpenAI key is held.
- Undo: choose the value you noted in step 1 in the **Provider** row. If the **API Key** field was empty before this run, empty it again. On **Dictations**, hover the row you added, click the trash button whose help text reads **Delete dictation** and confirm with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/openai-dictation-backend.md`](../../feature-catalog/transcription-models/openai-dictation-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-033
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/openai-dictation-backend.md`
