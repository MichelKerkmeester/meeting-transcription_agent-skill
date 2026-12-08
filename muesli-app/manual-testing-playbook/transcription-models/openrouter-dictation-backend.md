---
title: "MUE-034 -- OpenRouter dictation backend"
description: "This scenario checks OpenRouter dictation backend for MUE-034: a finished recording goes to OpenRouter and the returned text is saved."
version: 1.0.0.0
---

# MUE-034 -- OpenRouter dictation backend

---

## 1. OVERVIEW

This scenario checks that OpenRouter appears as a dictation provider and that its account, model and custom model rows show. It also checks that a typed custom model id stays saved after the settings pane is left. A failed hosted call can still be filled in by the local fallback model, so the rows are the clearest signal.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend, api-key, model-download, permission

Preconditions:
- Muesli is open and the Mac is online.
- OpenRouter is connected in the app, so the **Account** row reads **Connected** once **Provider** is **OpenRouter**.
- A local dictation model is downloaded, to act as the fallback.
- Microphone access, Accessibility and Input Monitoring are granted to muesli in macOS Privacy and Security.
- The fixture script is at hand to read one line aloud.

- Feature ID: MUE-034
- Feature Name: OpenRouter dictation backend
- Scenario Objective: With OpenRouter as the provider, the account and model rows show, one spoken line of the fixture script is saved as a dictation and a typed custom model id survives leaving the pane.
- Exact Prompt: `I want to dictate through OpenRouter and pin the transcription model I prefer.`

### Exact Command Sequence

1. Open **Settings**, choose **Dictations** and note the value in the **Provider** row.
2. In **Provider**, choose **OpenRouter**.
3. Open **Model** and choose an entry from the list.
4. Open **Shortcuts** and note the shortcut in the **Dictation** card and the line under it.
5. In TextEdit, start a dictation with that shortcut, read the first line of the fixture script aloud, then stop the dictation as the line on **Shortcuts** says.
6. Open **Dictations** and look at the newest row.
7. Back in **Settings**, choose **Dictations**, type `lantern/velmoor-transcribe` into the **Custom model ID** field and press Return.
8. Choose **General**, then **Dictations** again and read the **Custom model ID** field.

### Expected Signals

- Step 2: an **Account** row appears and reads **Connected**, a **Model** row and a **Custom model ID** row appear, while the local model row is retitled **Fallback model**.
- Step 3: the row shows the name of the entry you chose.
- Step 6: the newest row on **Dictations** holds a transcript of the line you read.
- Step 8: the **Custom model ID** field still holds `lantern/velmoor-transcribe`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the **Model** and **Custom model ID** rows appear, the newest row on **Dictations** holds a transcript of the line you read and the typed custom model id is still in the field after you leave the pane.
- FAIL when the rows stay hidden while **Account** reads **Connected** or a dictation saves no text on **Dictations** or the typed custom model id is gone when you return to the pane.

### Failure Triage

1. Read the **Account** row. The **Model** and **Custom model ID** rows show only while the account is connected.
2. Read the **Model** row. When the list fails to load the row offers **Retry** because the list needs the network.
3. Open **Dictations** and check whether **Recordings to recover** lists the attempt before you record FAIL.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no OpenRouter account is connected.
- Undo: choose an entry from the **Model** list so the custom id is replaced, then choose the value you noted in step 1 in the **Provider** row. On **Dictations**, hover the row you added, click the trash button whose help text reads **Delete dictation** and confirm with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/openrouter-dictation-backend.md`](../../feature-catalog/transcription-models/openrouter-dictation-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-034
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/openrouter-dictation-backend.md`
