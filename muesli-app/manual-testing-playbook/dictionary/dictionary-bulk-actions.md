---
title: "MUE-132 -- Dictionary bulk actions"
description: "This scenario checks Dictionary bulk actions for MUE-132: two selected words take one tag, the count follows a filter and one confirmation deletes both."
version: 1.0.0.0
---

# MUE-132 -- Dictionary bulk actions

---

## 1. OVERVIEW

This scenario checks the row checkboxes, the selection bar and the tag action that apply to many words at once. A filter hides one selected word, so the count must follow the visible rows. The delete confirmation names the number of words it removes.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No dictionary word is spelled `Velmoor` or `Kestrelite` and no word carries the tag `lantern`.

- Feature ID: MUE-132
- Feature Name: Dictionary bulk actions
- Scenario Objective: Two selected fixture words take one tag, the count follows a filter and the delete dialog removes both after it names them.
- Exact Prompt: `I want to tag several dictionary words at once and then delete them together.`

### Exact Command Sequence

1. Open Muesli and click **Dictionary** in the sidebar.
2. Click **Add new**, type `Velmoor` into the **Word** field and click the button whose help text reads **Add word**.
3. Click **Add new** again, type `Kestrelite` into **Word** and click the button whose help text reads **Add word**.
4. Click the checkbox at the left of the `Velmoor` row and the same box in the `Kestrelite` row.
5. Click **Add tag**, type `lantern` into the **New tag** field and press Return.
6. Type `Velmoor` into the search field that reads **Search words and replacements**.
7. Click **Clear filters**, then click **Delete** in the selection bar.
8. Check the dialog title and click **Delete** in the dialog.

### Expected Signals

- Step 4: a bar shows `2 selected` with **Add tag**, **Delete** and **Clear selection**.
- Step 5: both fixture rows show a `lantern` chip.
- Step 6: only the `Velmoor` row remains and the bar shows `1 selected`.
- Step 7: the dialog is titled `Delete 2 words?` and its message says the words leave the dictionary.
- Step 8: both fixture rows disappear and the bar no longer shows a selection.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when one tag lands on two selected words, the count drops to one while a filter hides a row and the confirmation deletes both fixture rows.
- FAIL when a row has no checkbox, or **Add tag** leaves one fixture row untagged, or the count ignores the filter, or a fixture row survives the confirmation.

### Failure Triage

1. Click the checkbox in the column header, whose help text reads **Select all shown words**, and check that the count matches the listed rows. Click it again to clear the selection and delete nothing while your own words are selected.
2. Click **Clear filters** and check that both fixture rows are listed before deleting.
3. Open the tag cell of a row and check the editor for the `lantern` chip.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a word spelled `Velmoor` already exists and must stay.
- Undo: nothing to undo when step 8 ran. Otherwise select both fixture rows and click **Delete**, then confirm the dialog.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/dictionary-bulk-actions.md`](../../feature-catalog/dictionary/dictionary-bulk-actions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-132
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/dictionary-bulk-actions.md`
