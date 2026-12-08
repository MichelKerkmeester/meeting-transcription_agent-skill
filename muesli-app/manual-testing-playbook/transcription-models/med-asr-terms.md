---
title: "MUE-022 -- MedASR license terms"
description: "This scenario checks MedASR license terms for MUE-022: the terms alert waits for an answer and only an accepted answer starts the download."
version: 1.0.0.0
---

# MUE-022 -- MedASR license terms

---

## 1. OVERVIEW

This scenario checks the terms alert that stands between a person and the MedASR model. It reads the alert and answers it with **Cancel** once and with **Agree & Continue** the second time. Then it follows the download that the accepted answer starts. The alert appears only on a Mac where these terms have not been accepted yet.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- The MedASR terms have not been accepted on this Mac.
- MedASR is not downloaded on this Mac.
- The **MedASR** card shows in the **Dictation** category.
- The Mac has a working internet connection and about 212 MB of free disk space.

- Feature ID: MUE-022
- Feature Name: MedASR license terms
- Scenario Objective: The terms alert shows the agreement, records nothing on **Cancel**, starts the download after **Agree & Continue** and leaves the card offering a selection action.
- Exact Prompt: `I want to download MedASR and see the terms muesli asks me to accept before it starts.`

### Exact Command Sequence

1. Click **Models** in the sidebar and click **Dictation**.
2. Find the **MedASR** card and click **Download**.
3. Read the alert, scroll the agreement to its end and click **Cancel**.
4. Read the **MedASR** card again.
5. Click **Download** once more and click **Agree & Continue** in the alert.
6. Wait until the card stops reporting progress.
7. Read the badge and the buttons on the **MedASR** card.

### Expected Signals

- Step 2: an alert titled **MedASR terms** appears with a block of terms you can scroll and the buttons **Agree & Continue** and **Cancel**.
- Step 3: **Cancel** closes the alert.
- Step 4: the card still reads **Download** and no progress bar is under it.
- Step 5: the alert appears again and **Agree & Continue** closes it.
- Step 6: a progress bar runs under the card with a line that reports the transfer.
- Step 7: the badge reads **Downloaded** and the button reads **Set Active**. No terms alert comes back.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the alert comes before the download, **Cancel** leaves the card on **Download** and **Agree & Continue** starts a transfer that ends as **Downloaded** with no second prompt.
- FAIL when the download starts before an answer is given. It also fails when **Cancel** starts the transfer or **Agree & Continue** closes the alert with no download.

### Failure Triage

1. Check that **Cancel** was clicked and not **Agree & Continue**, because the first button of the alert accepts the terms.
2. Check the Mac's network connection and free disk space.
3. Quit and reopen Muesli and press **Download** on the **MedASR** card once more.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the terms were already accepted on this Mac, so the alert no longer appears.
- Undo: on the **MedASR** card click the trash button and confirm **Delete** so the files this run downloaded are removed again. The acceptance stays recorded because the app offers no control that withdraws it.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/med-asr-terms.md`](../../feature-catalog/transcription-models/med-asr-terms.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-022
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/med-asr-terms.md`
