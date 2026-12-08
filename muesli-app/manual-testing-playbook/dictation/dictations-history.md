---
title: "MUE-015 -- Dictations history"
description: "This scenario checks Dictations history for MUE-015: a new take appears under TODAY with expand, copy and delete working on its row."
version: 1.0.0.0
---

# MUE-015 -- Dictations history

---

## 1. OVERVIEW

This scenario checks that a dictation lands in the history list under the day it was made and that its row expands, copies and deletes. It uses one fixture take so no earlier dictation is touched.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- A local dictation model is downloaded from **Models**.
- Microphone and Accessibility are granted to muesli in System Settings.
- The **Privacy** switch on the **Timeline** page is off.
- TextEdit is open with an empty document.

- Feature ID: MUE-015
- Feature Name: Dictations history
- Scenario Objective: One fixture take shows under **TODAY**, expands with **Show more**, copies on a click and leaves the list after **Delete**.
- Exact Prompt: `I want to find an earlier dictation in the list and read it again or remove it.`

### Exact Command Sequence

1. Click in the empty TextEdit document.
2. Start a dictation with your dictation shortcut, read aloud the first three fixture lines about the planning check-in, the budget and the Kestrelite frames, then stop it.
3. Open **Dictations** in the sidebar.
4. Click **Show more** under the row text.
5. Click the row text once.
6. Hover the row and click the trash button whose help reads **Delete dictation**.
7. Click **Delete** in the alert.

### Expected Signals

- Step 2: the words you read appear in TextEdit.
- Step 3: a **TODAY** header sits above a row with the time and the start of what you read.
- Step 4: the row shows the whole text and the button now reads **Show less**.
- Step 5: **Copied** appears beside the row actions.
- Step 6: an alert titled **Delete Dictation** appears with the text **Are you sure you want to delete this dictation? This cannot be undone.**
- Step 7: the row leaves the list and, when no row is left, the list shows **No dictations yet**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the take shows under **TODAY**, **Show more** expands it, one click shows **Copied** and **Delete** removes the row.
- FAIL when no row appears under **TODAY**, **Show more** leaves the short text, **Copied** never shows or the row stays after **Delete**.

### Failure Triage

1. Reopen **Dictations** and check whether the row is still missing.
2. Open the date menu and choose **All time** in case a time range hides the row.
3. Check the app filter menu reads **All apps** in case an app filter hides the row.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no local dictation model is downloaded.
- Undo: delete the take with the trash button on its row, choose **All time** in the date menu and close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/dictations-history.md`](../../feature-catalog/dictation/dictations-history.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-015
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/dictations-history.md`
