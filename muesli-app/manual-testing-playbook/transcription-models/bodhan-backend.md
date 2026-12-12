---
title: "MUE-026 -- Bodhan speech backend"
description: "This scenario checks Bodhan speech backend for MUE-026: both Bodhan cards switch precision and the Flex choices reach Settings"
version: 1.0.0.0
---

# MUE-026 -- Bodhan speech backend

---

## 1. OVERVIEW

This scenario checks the **Bodhan Core** and **Bodhan Flex** cards, the **Precision**, **Language** and **Output** menus they carry and the rows that Settings then shows. It matters because **Output** exists only on the Flex model, so a lost control there leaves a user with the wrong script and no warning. A dictation with the Flex model closes the loop and proves the choice reaches the text.

---

## 2. SCENARIO CONTRACT

Needs: model-download, recording, permission

Preconditions:
- **Dictations** shows **Record Voice Note**, which it does only when the setup chose voice notes. Without that button, replace the voice note step by a dictation: hold the dictation key in an empty TextEdit document and read the same text. That also needs Accessibility.
- Muesli is installed and open.
- macOS is version 15 or later.
- Both **Bodhan Flex** tiers are downloaded in **Models**, so **Set Active** stays available after step 3.
- In **Settings**, **Dictations**, **Speech Recognition**, **Provider** is **Local**.
- muesli holds Microphone permission in macOS Privacy & Security.

- Feature ID: MUE-026
- Feature Name: Bodhan speech backend
- Scenario Objective: The **Precision**, **Output** and language controls on the **Bodhan Flex** card reach Settings and a dictation then returns text.
- Exact Prompt: `I want to choose the Bodhan Flex precision and output script, then dictate the fixture script with that model.`

### Exact Command Sequence

1. Open **Models** in the sidebar, choose **Dictation** and note the card that shows **Active**.
2. In the **Bodhan Flex** card, open **Precision** and choose **Pro**.
3. Open **Precision** again and choose **Lite**.
4. Open **Output** on the same card and choose **Romanized**.
5. Click **Set Active** on the **Bodhan Flex** card if the card does not already show **Active**.
6. Open **Settings**, choose **Dictations** and read the rows under **Speech Recognition**.
7. Open **Dictations** in the sidebar, click **Record Voice Note** and read the fixture script aloud.
8. Click **Stop Voice Note** and wait for the list to change.

### Expected Signals

- Step 2: the size label beside the title reads `~2.46 GB`.
- Step 3: the size label reads `~1.27 GB` again.
- Step 4: the **Output** menu closes on **Romanized**.
- Step 5: an **Active** badge appears next to the title.
- Step 6: a **Bodhan language** row and a **Bodhan output** row appear. **Bodhan output** reads **Romanized**.
- Step 7: the button now reads **Stop Voice Note**.
- Step 8: a new dictation row appears with text.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the size label follows the **Precision** choice, **Bodhan output** reads **Romanized** in Settings and the new dictation row holds text.
- FAIL when the **Output** menu is missing from the **Bodhan Flex** card, the size label ignores **Precision**, **Bodhan output** is missing in Settings or no new dictation row appears after you stop.

### Failure Triage

1. Return to **Models**, **Dictation** and check the **Bodhan Flex** card still shows the **Precision** tier you chose.
2. Check that **Dictation model** in **Settings**, **Dictations** names the Flex model before you judge the two rows.
3. Wait one more minute before judging the missing row, because the first run prepares the model.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no **Bodhan Flex** model is downloaded, so the card offers only **Download**.
- Undo: set **Bodhan output** back to the value it showed before step 4, set **Precision** back to the tier it showed before step 2, click **Set Active** on the card you noted in step 1, then select the new row in **Dictations**, press Control-X and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/bodhan-backend.md`](../../feature-catalog/transcription-models/bodhan-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-026
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/bodhan-backend.md`
