---
title: "MUE-029 -- SenseVoice backend"
description: "This scenario checks SenseVoice backend for MUE-029: the card lives in the experimental group and returns text without a language menu"
version: 1.0.0.0
---

# MUE-029 -- SenseVoice backend

---

## 1. OVERVIEW

This scenario checks that **SenseVoice Small** appears inside **Experimental**, carries no language or precision control and still returns text for a dictation. It matters because a missing control and a deliberately omitted control look the same unless the group that holds the card is checked first.

---

## 2. SCENARIO CONTRACT

Needs: model-download, recording, permission

Preconditions:
- **Dictations** shows **Record Voice Note**, which it does only when the setup chose voice notes. Without that button, replace the voice note step by a dictation: hold the dictation key in an empty TextEdit document and read the same text. That also needs Accessibility.
- Muesli is installed and open.
- The **SenseVoice Small** model is downloaded in **Models**.
- In **Settings**, **Dictations**, **Speech Recognition**, **Provider** is **Local**.
- muesli holds Microphone permission in macOS Privacy & Security.

- Feature ID: MUE-029
- Feature Name: SenseVoice backend
- Scenario Objective: **SenseVoice Small** opens from **Experimental**, offers no language choice and returns text for the fixture script.
- Exact Prompt: `I want to try the small SenseVoice model for a dictation and see what it asks me to choose first.`

### Exact Command Sequence

1. Open **Models** in the sidebar, choose **Dictation** and note the card that shows **Active**.
2. Scroll to **Experimental** and open the group.
3. Find the **SenseVoice Small** card and click **Set Active** if the card does not already show **Active**.
4. Open **Settings**, choose **Dictations** and read **Dictation model** under **Speech Recognition**.
5. Open **Dictations** in the sidebar, click **Record Voice Note** and read the fixture script aloud.
6. Click **Stop Voice Note** and wait for the list to change.

### Expected Signals

- Step 2: the group opens and an **Early access** badge shows beside **Experimental**.
- Step 3: the card shows a description, a size label and the action buttons only, with no **Language** and no **Precision** control. An **Active** badge appears.
- Step 4: **Dictation model** names the SenseVoice model and no language row sits under it.
- Step 5: the button reads **Stop Voice Note**.
- Step 6: a new dictation row appears with text.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card is found inside **Experimental**, carries no language control and a dictation returns text.
- FAIL when the card has disappeared from **Experimental**, a **Language** menu appears on it or no new dictation row appears after you stop.

### Failure Triage

1. Check that **Dictation model** in **Settings**, **Dictations** names the SenseVoice model before judging the missing row.
2. Collapse **Experimental** and open it again, then check the card is still listed.
3. Dictate the fixture script once more and check whether text arrives on that run.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no SenseVoice model is downloaded, so the card offers only **Download**.
- Undo: click **Set Active** on the card you noted in step 1, then select the new row in **Dictations**, press Control-X and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/sense-voice-backend.md`](../../feature-catalog/transcription-models/sense-voice-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-029
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/sense-voice-backend.md`
