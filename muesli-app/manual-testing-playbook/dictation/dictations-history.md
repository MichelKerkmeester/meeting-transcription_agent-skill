---
title: "MUE-015 -- Dictations history"
description: "This scenario checks Dictations history for MUE-015: a new take appears as one line under TODAY, and the keyboard shows it in full, copies it and deletes it."
version: 1.0.0.0
---

# MUE-015 -- Dictations history

---

## 1. OVERVIEW

This scenario checks that a dictation lands in the history list as one line under the day it was made, and that Command-Y shows it in full, Return copies it and the action panel deletes it. The row has no buttons of its own, so a key that does nothing leaves the text out of reach. It uses one fixture take so no earlier dictation is touched.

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
- Scenario Objective: One fixture take shows under **TODAY**, opens in full with Command-Y, copies on Return and leaves the list after **Delete dictation…**.
- Exact Prompt: `I want to find an earlier dictation in the list and read it again or remove it.`

### Exact Command Sequence

1. Click in the empty TextEdit document.
2. Start a dictation with your dictation shortcut, read aloud the first three fixture lines about the planning check-in, the budget and the Kestrelite frames, then stop it.
3. Open **Dictations** in the sidebar.
4. Press Command-Y.
5. Press Return.
6. Press Command-K and choose **Delete dictation…**.
7. Click **Delete** in the alert.

### Expected Signals

- Step 2: the words you read appear in TextEdit.
- Step 3: the search field is at the top with a gray line of figures under it, and a **TODAY** header sits above a one-line row with the time on the left, the start of what you read and **TextEdit** on the right. The row is highlighted and the bottom bar reads **Copy** with a Return key cap.
- Step 4: the whole text shows under the row.
- Step 5: the bottom bar reads **Copied** for about three seconds.
- Step 6: the panel lists **Copy**, **Paste to front app** with Command-Return, **Hide details** with Command-Y and **Delete dictation…** in coral with Control-X, and an alert titled **Delete Dictation** appears with the text **Are you sure you want to delete this dictation? This cannot be undone.**
- Step 7: the row leaves the list and, when no row is left, the list shows **No dictations yet**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the take shows under **TODAY**, Command-Y shows it in full, Return shows **Copied** and **Delete** removes the row.
- FAIL when no row appears under **TODAY**, Command-Y shows nothing more, **Copied** never shows or the row stays after **Delete**.

### Failure Triage

1. Reopen **Dictations** and check whether the row is still missing. Click the search field once if a key does nothing, since the list keys work only while the keyboard sits in the window.
2. Open the date menu and choose **All time** in case a time range hides the row.
3. Check the app filter menu reads **All apps** in case an app filter hides the row.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no local dictation model is downloaded.
- Undo: delete the take with **Delete dictation…** in the action panel, choose **All time** in the date menu and close the TextEdit document without saving.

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
