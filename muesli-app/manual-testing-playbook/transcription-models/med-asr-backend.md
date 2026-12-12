---
title: "MUE-030 -- MedASR backend"
description: "This scenario checks MedASR backend for MUE-030: the terms alert guards the first download and the accepted model then dictates"
version: 1.0.0.0
---

# MUE-030 -- MedASR backend

---

## 1. OVERVIEW

This scenario checks the **MedASR terms** alert that appears before the model is downloaded, that **Cancel** leaves the model untouched and that **Agree & Continue** then lets the model run a dictation. It matters because the terms gate is the only step between a user and a medically tuned model, so a gate that can be bypassed or that blocks every later use breaks both trust and the feature.

---

## 2. SCENARIO CONTRACT

Needs: model-download, recording, permission

Preconditions:
- **Dictations** shows **Record Voice Note**, which it does only when the setup chose voice notes. Without that button, replace the voice note step by a dictation: hold the dictation key in an empty TextEdit document and read the same text. That also needs Accessibility.
- Muesli is installed and open.
- **MedASR** is not downloaded and its terms were never accepted on this Mac.
- Another dictation model is active, so one card shows **Active** in step 1.
- In **Settings**, **Dictations**, **Speech Recognition**, **Provider** is **Local**.
- muesli holds Microphone permission in macOS Privacy & Security.
- The Mac has an internet connection for the model download.

- Feature ID: MUE-030
- Feature Name: MedASR backend
- Scenario Objective: **Cancel** leaves MedASR undownloaded, **Agree & Continue** saves the acceptance and a dictation then returns text.
- Exact Prompt: `I want to read the MedASR terms, cancel once and then accept them so I can dictate with that model.`

### Exact Command Sequence

1. Open **Models** in the sidebar, choose **Dictation** and note the card that shows **Active**.
2. Find the **MedASR** card and click **Download**.
3. Click **Cancel** in the alert.
4. Click **Download** again and click **Agree & Continue**.
5. Wait until the card shows **Set Active** and click it.
6. Open **Settings**, choose **Dictations** and read **Dictation model** under **Speech Recognition**.
7. Open **Dictations** in the sidebar, click **Record Voice Note** and read the fixture script aloud.
8. Click **Stop Voice Note** and wait for the list to change.

### Expected Signals

- Step 2: an alert titled **MedASR terms** opens with the line **Review Google's terms before using MedASR.**, a scrollable terms area and the buttons **Agree & Continue** and **Cancel**.
- Step 3: the alert closes and the card still offers **Download** with no **Active** badge.
- Step 4: the alert closes and a download line appears under the card.
- Step 5: an **Active** badge appears and no alert opens this time.
- Step 6: **Dictation model** names the MedASR model.
- Step 7: the button reads **Stop Voice Note**.
- Step 8: a new dictation row appears with text.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the alert appears before any download, only **Agree & Continue** leads to an **Active** model and that model then returns text.
- FAIL when the download starts without the alert, **Cancel** still downloads or activates the model, **Agree & Continue** does not resume the download or no new dictation row appears after you stop.

### Failure Triage

1. Reopen **Models** and check the **MedASR** card shows **Set Active** or **Active** before you judge the alert.
2. Check whether an earlier run already accepted the terms on this Mac, because deleting the model does not clear that acceptance.
3. Scroll inside the alert to confirm the terms text loaded, so an empty alert is not mistaken for a refusal.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the terms were already accepted on this Mac, so the alert never appears.
- Undo: click **Set Active** on the card you noted in step 1, then select the new row in **Dictations**, press Control-X and confirm **Delete**. The accepted terms stay on this Mac, so a later run needs a Mac where they were never accepted.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/med-asr-backend.md`](../../feature-catalog/transcription-models/med-asr-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-030
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/med-asr-backend.md`
