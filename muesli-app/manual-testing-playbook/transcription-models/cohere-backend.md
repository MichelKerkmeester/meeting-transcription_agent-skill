---
title: "MUE-028 -- Cohere Transcribe backend"
description: "This scenario checks Cohere Transcribe backend for MUE-028: the Cohere card saves a language and text arrives only after the stop"
version: 1.0.0.0
---

# MUE-028 -- Cohere Transcribe backend

---

## 1. OVERVIEW

This scenario checks the **Cohere Transcribe** card, the **Cohere language** row it drives and the live preview control that Cohere does not offer. It matters because Cohere returns text only after the whole recording is processed, so a hidden language choice or an empty row is easy to misread as a model fault.

---

## 2. SCENARIO CONTRACT

Needs: model-download, recording, permission

Preconditions:
- **Dictations** shows **Record Voice Note**, which it does only when the setup chose voice notes. Without that button, replace the voice note step by a dictation: hold the dictation key in an empty TextEdit document and read the same text. That also needs Accessibility.
- Muesli is installed and open.
- macOS is version 15 or later.
- The **Cohere Transcribe** model is downloaded in **Models**.
- In **Settings**, **Dictations**, **Speech Recognition**, **Provider** is **Local**.
- muesli holds Microphone permission in macOS Privacy & Security.

- Feature ID: MUE-028
- Feature Name: Cohere Transcribe backend
- Scenario Objective: The **Cohere language** choice follows the card, no live preview row appears for Cohere and a dictation returns text after the stop.
- Exact Prompt: `I want to dictate with Cohere in English and see the words only after I stop speaking.`

### Exact Command Sequence

1. Open **Models** in the sidebar, choose **Dictation** and note the card that shows **Active**.
2. Find the **Cohere Transcribe** card and click **Set Active** if the card does not already show **Active**.
3. Open the **Language** menu on the same card and choose **German**.
4. Open **Settings**, choose **Dictations** and read the rows under **Speech Recognition**.
5. Return to **Models**, **Dictation** and set the card **Language** back to **English**.
6. Open **Dictations** in the sidebar, click **Record Voice Note** and read the fixture script aloud.
7. Click **Stop Voice Note** and wait for the list to change.

### Expected Signals

- Step 2: an **Active** badge appears next to **Cohere Transcribe**.
- Step 3: the menu closes on **German**.
- Step 4: **Dictation model** names the Cohere model, **Cohere language** shows **German** and no **Watch text appear during hands-free mode** row is present.
- Step 5: the card menu shows **English** again.
- Step 6: the button reads **Stop Voice Note** and the list does not change while you speak.
- Step 7: a new dictation row appears with text.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when **Cohere language** follows the card menu, no preview row shows for Cohere and the new row gains text after the stop.
- FAIL when the **Cohere Transcribe** card has no **Language** menu, **Cohere language** keeps an older value, the preview row appears for Cohere or no new dictation row appears after you stop.

### Failure Triage

1. Check that **Dictation model** names the Cohere model before you judge the **Cohere language** row.
2. Wait one more minute before judging the missing row, because Cohere decodes the whole file in one pass.
3. Dictate the fixture script once more and check whether words arrive on that run.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Cohere model is downloaded, so the card offers only **Download**.
- Undo: click **Set Active** on the card you noted in step 1, set the card **Language** back to the value it showed before step 3, then select the new row in **Dictations**, press Control-X and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/cohere-backend.md`](../../feature-catalog/transcription-models/cohere-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-028
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/cohere-backend.md`
