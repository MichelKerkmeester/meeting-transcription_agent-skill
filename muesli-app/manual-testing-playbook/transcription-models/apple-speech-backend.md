---
title: "MUE-031 -- Apple Speech backend"
description: "This scenario checks Apple Speech backend for MUE-031: the system managed card needs no download and serves dictation and live text"
version: 1.0.0.0
---

# MUE-031 -- Apple Speech backend

---

## 1. OVERVIEW

This scenario checks the **Apple Speech** card that macOS fills, the locale menu it carries and the switch that makes it supply live and final meeting text. It matters because the model has no files to download and no **Delete** button, so a broken card looks exactly like a system managed one.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- **Dictations** shows **Record Voice Note**, which it does only when the setup chose voice notes. Without that button, replace the voice note step by a dictation: hold the dictation key in an empty TextEdit document and read the same text. That also needs Accessibility.
- Muesli is installed and open on macOS 26 or later.
- The **Apple Speech** card appears in **Models**, **Dictation**.
- In **Settings**, **Dictations**, **Speech Recognition**, **Provider** is **Local**.
- muesli holds Microphone permission in macOS Privacy & Security.
- The Mac has an internet connection for the first use of a speech language.
- Note the **Live transcript model** value in **Settings**, **Meetings** before step 1, so Undo can put it back.

- Feature ID: MUE-031
- Feature Name: Apple Speech backend
- Scenario Objective: **Apple Speech** becomes the dictation model and the live caption model, shows a locale choice and a system managed size and returns text for the fixture script.
- Exact Prompt: `I want to dictate with the speech model that comes with the Mac and check which language it uses.`

### Exact Command Sequence

1. Open **Models** in the sidebar, choose **Dictation** and note the card that shows **Active**.
2. Find the **Apple Speech** card and open its **Language** menu.
3. Choose the entry for English if it is not the one already selected.
4. Click **Set Active** on the same card if it does not already show **Active**.
5. Open **Settings**, choose **Dictations** and read **Dictation model** under **Speech Recognition**.
6. Open **Dictations** in the sidebar, click **Record Voice Note** and read the fixture script aloud.
7. Click **Stop Voice Note** and wait for the list to change.
8. Open **Models**, choose **Live Meetings** and click **Set Active** on the **Apple Speech** card there if it does not already show **Active**.
9. Open **Settings**, choose **Meetings** and read the rows under **Transcription**.

### Expected Signals

- Step 2: the card shows **System managed** beside the title and a badge that reads either **Available** or **Active**, with no **Delete** button. The menu lists the system language entry first.
- Step 3: the menu closes on an English entry and shows that entry again when you return to the page.
- Step 4: an **Active** badge appears next to **Apple Speech**.
- Step 5: **Dictation model** names Apple Speech.
- Step 6: the button reads **Stop Voice Note**.
- Step 7: a new dictation row appears with text.
- Step 8: the **Live Meetings** card for **Apple Speech** shows an **Active** badge.
- Step 9: **Live transcript model** carries the line **Creates the live and final transcript.**, **Final transcript** shows the model name as plain text and the **Language** row beneath it reads **Set in Models → Apple Speech**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card offers a locale menu with **System managed** and no **Delete**, both the dictation and the live transcript use it and the dictation returns text.
- FAIL when the card shows **Download** or **Delete**, the **Language** menu offers no locale entries, no new dictation row appears after you stop or Settings names another model for the live and final text.

### Failure Triage

1. Check the macOS version is 26 or later, because the card does not exist on an older system.
2. Reopen **Models** and check the **Language** menu keeps your entry after the page reloads.
3. Dictate once more and wait a little longer, because the system installs a language asset before the first result.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Mac runs an older macOS, so no **Apple Speech** card exists.
- Undo: set the card **Language** menu back to the entry it showed before step 3, click **Set Active** on the card you noted in step 1, set **Live transcript model** back to the value you noted and select the new row in **Dictations**, press Control-X and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/apple-speech-backend.md`](../../feature-catalog/transcription-models/apple-speech-backend.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-031
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/apple-speech-backend.md`
