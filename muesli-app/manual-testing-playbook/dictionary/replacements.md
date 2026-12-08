---
title: "MUE-127 -- Word replacements"
description: "This scenario checks Word replacements for MUE-127: an edited replacement survives an import that carries no replacement for that word"
version: 1.0.0.0
---

# MUE-127 -- Word replacements

---

## 1. OVERVIEW

This scenario checks the **Replace with** field of a saved dictionary word and the rule an import follows. A word is added without a replacement, exported, then given a replacement by hand. Importing that older file must leave the hand written replacement in place, because an import that cleared it would undo the text the person chose.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No word in the dictionary is spelled `lantern`.
- A folder you can write to is open in Finder for the exported file.

- Feature ID: MUE-127
- Feature Name: Word replacements
- Scenario Objective: A replacement typed into a saved word stays in place after a dictionary file that has no replacement for that word is imported.
- Exact Prompt: `I want the replacement I typed to survive when I import an older copy of my dictionary.`

### Exact Command Sequence

1. Click **Dictionary** in the sidebar.
2. Click **Add new**, type `lantern` into the **Word** field, leave the **Replace with** field empty and click the button whose help text reads **Add word**.
3. Click **Export** and save the file as `muesli-dictionary.json` in the folder from the preconditions.
4. Read the alert titled **Dictionary** and click **OK**.
5. Type `lantern frame` into the **Replace with** cell of the `lantern` row and click the button whose help text reads **Save word**.
6. Click **Import** and choose the file you saved in step 3.
7. Read the message in the alert and click **OK**.

### Expected Signals

- Step 2: a row for `lantern` appears and its **Replace with** cell is empty.
- Step 4: the alert reports `Exported <total> dictionary entries.`, where the total is the number of words the page lists, your own words included.
- Step 5: the **Replace with** cell of the row holds `lantern frame`.
- Step 6: an alert titled **Dictionary** appears.
- Step 7: the message reads `All dictionary entries were already present.` and the **Replace with** cell of the row still holds `lantern frame`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the row still holds `lantern frame` after the import and the alert says all dictionary entries were already present.
- FAIL when the import empties the **Replace with** cell or the alert reports an imported entry or an updated entry.

### Failure Triage

1. Click **OK** and read the **Replace with** cell of the `lantern` row once more.
2. Quit and reopen Muesli, open **Dictionary** and check that the row still holds `lantern frame`.
3. Check that the file from step 3 was saved before you typed the replacement in step 5.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a word spelled `lantern` already exists and must stay.
- Undo: Click the trash button in the `lantern` row, whose help text reads **Delete word**, then delete `muesli-dictionary.json` from that folder.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/replacements.md`](../../feature-catalog/dictionary/replacements.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-127
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/replacements.md`
