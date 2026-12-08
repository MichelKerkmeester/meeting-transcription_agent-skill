---
title: "MUE-128 -- Import and export the dictionary"
description: "This scenario checks Import and export the dictionary for MUE-128: the word list goes out to a JSON file and the same file brings a deleted fixture word back with a count of what it added."
version: 1.0.0.0
---

# MUE-128 -- Import and export the dictionary

---

## 1. OVERVIEW

This scenario checks that the Dictionary screen writes every word to a JSON file and reads the same file back. The fixture word is deleted first, so the import must report one new entry and restore the row. Threshold adjustments and unreadable files are not part of this run.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No dictionary word is spelled `Velmoor`.
- A folder the tester can write to is open, for example the Desktop.
- The Dictionary screen shows no active filter.

- Feature ID: MUE-128
- Feature Name: Import and export the dictionary
- Scenario Objective: A save writes a JSON file that holds every word, and importing it after one word is deleted restores that word and reports one new entry.
- Exact Prompt: `I want to save my dictionary to a file and load it back so a word I removed returns.`

### Exact Command Sequence

1. Open Muesli and click **Dictionary** in the sidebar.
2. Note how many rows the word list shows.
3. Click **Add new**, type `Velmoor` into the **Word** field and click the button whose help text reads **Add word**.
4. Click **Export**, choose the Desktop and keep the name `muesli-dictionary.json`, then click **Export** in the panel.
5. In the `Velmoor` row, click the button whose help text reads **Delete word**.
6. Click **Import** and choose the `muesli-dictionary.json` file on the Desktop.
7. Check the alert titled **Dictionary**.

### Expected Signals

- Step 3: a `Velmoor` row appears in the list and the bar above the list shows one more word.
- Step 4: the alert titled **Dictionary** gives the number of entries it exported and `muesli-dictionary.json` is on the Desktop.
- Step 5: the `Velmoor` row disappears.
- Step 7: the alert reports one new entry and the `Velmoor` row is back in the list.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the file lands in the chosen folder, the export alert names the number of entries and the import restores `Velmoor` with a report of one new entry.
- FAIL when no file is written, or the import alert reports no new entry, or the `Velmoor` row stays missing.

### Failure Triage

1. Click **Import** again with the same file and check that the alert reads **All dictionary entries were already present.**
2. Click **Export** a second time and compare the reported number with the row count of the word list.
3. Check that the name in the save panel ends with `.json` before saving.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a word spelled `Velmoor` already exists and must stay.
- Undo: click the button in the `Velmoor` row whose help text reads **Delete word**, then move `muesli-dictionary.json` from the Desktop to the Trash.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/dictionary-import-export.md`](../../feature-catalog/dictionary/dictionary-import-export.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-128
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/dictionary-import-export.md`
