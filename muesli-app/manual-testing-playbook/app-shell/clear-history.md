---
title: "MUE-229 -- Clear history"
description: "This scenario checks Clear history for MUE-229: each history button opens its own confirmation and only the confirmed button removes the saved items"
version: 1.0.0.0
---

# MUE-229 -- Clear history

---

## 1. OVERVIEW

This scenario checks that each history button in the General settings pane opens its own confirmation and that only the confirmed button removes the saved items. The buttons delete everything in one press, so a confirmation that names the wrong history or a cancel that still deletes is the failure that costs a user their notes.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and its dashboard window is open.
- Step 6 deletes every dictation. Run steps 6 and 7 only in a spare macOS account or a new install whose one dictation is the fixture script. In your own library stop after step 5 and judge steps 1 to 5.
- The library holds a dictation of the fixture script.
- No dictation, recovery or audio import is running.

- Feature ID: MUE-229
- Feature Name: Clear history
- Scenario Objective: Both buttons ask for confirmation, cancel changes nothing and the confirmed dictation button empties the dictation list.
- Exact Prompt: `I want to clear my saved dictations and check the warning before anything is deleted.`

### Exact Command Sequence

1. Click **Dictations** in the sidebar and note the rows in the list.
2. Click **Settings** in the sidebar and choose **General** in the section picker.
3. Click **Clear dictation history**, read the alert and click **Cancel**.
4. Click **Clear meeting history**, read the alert and click **Cancel**.
5. Click **Dictations** in the sidebar.
6. Only in a spare account or new install, as the preconditions say: click **Settings** in the sidebar, click **Clear dictation history** and click **Clear Dictations**.
7. Click **Dictations** in the sidebar.

### Expected Signals

- Step 1: the list holds the dictation of the fixture words.
- Step 3: an alert titled **Clear dictation history?** shows, its message says that all saved dictations go and the buttons read **Cancel** and **Clear Dictations**.
- Step 4: an alert titled **Clear meeting history?** shows with the buttons **Cancel** and **Clear Meetings**.
- Step 5: the dictation is still in the list, so **Cancel** changed nothing.
- Step 6: the alert closes and no error alert follows.
- Step 7: the list shows the empty state **No dictations yet**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when each button opens its own named alert, **Cancel** leaves the list as it was and, when step 6 was run, the dictation list is empty afterwards
- FAIL when an alert names the other history, **Cancel** removes something or the confirmed step leaves dictations behind

### Failure Triage

1. Click **Dictations** in the sidebar and check whether the rows are still listed.
2. Quit and reopen muesli and open the Dictations page again.
3. Open Settings and check that no error alert titled **Couldn't Clear Dictation History** appeared.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no fixture dictation exists. Skipping steps 6 and 7 in your own library is not a `SKIP`.
- Undo: if you stopped after step 5, delete the fixture dictation on its row. Cleared dictations cannot be brought back.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/clear-history.md`](../../feature-catalog/app-shell/clear-history.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-229
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/clear-history.md`
