---
title: "MUE-131 -- Dictionary tags"
description: "This scenario checks Dictionary tags for MUE-131: a tag added to one word shows on its row and narrows the word list."
version: 1.0.0.0
---

# MUE-131 -- Dictionary tags

---

## 1. OVERVIEW

This scenario checks that a tag added to one dictionary word shows on its row and narrows the word list to that word. Tags are how a long dictionary stays findable.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No dictionary word is spelled `Velmoor` and no word carries the tag `lantern`.

- Feature ID: MUE-131
- Feature Name: Dictionary tags
- Scenario Objective: A tag added to the fixture word shows as a chip on its row and the tag filter then shows only that word.
- Exact Prompt: `I want to tag a word in my dictionary and then see only the words with that tag.`

### Exact Command Sequence

1. Open Muesli and click **Dictionary** in the sidebar.
2. Click **Add new**, type `Velmoor` into the **Word** field and click the button whose help text reads **Add word**.
3. In the row of `Velmoor`, click the cell under **Tags**. Its help text reads **Edit tags**.
4. Type `lantern` into the **New tag** field and press Return.
5. Click outside the editor, open the picker that reads **All tags** and choose `lantern (1)`.

### Expected Signals

- Step 2: a row for `Velmoor` appears in the word list.
- Step 4: a `lantern` chip shows in the editor and in the row.
- Step 5: the list shows the `Velmoor` row and no other word, and a **Clear filters** button appears.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the chip shows on the row and the tag filter leaves only `Velmoor`.
- FAIL when no chip appears after Return, or the filtered list shows a word that does not carry the tag.

### Failure Triage

1. Click **Clear filters** and check that the `Velmoor` row still carries the chip.
2. Quit and reopen Muesli, then check whether the chip is still there.
3. Open the tag picker again and check that `lantern (1)` is still offered.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a word spelled `Velmoor` already exists and must stay.
- Undo: click **Clear filters**, then click the button in the `Velmoor` row whose help text reads **Delete word**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/dictionary-tags.md`](../../feature-catalog/dictionary/dictionary-tags.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-131
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/dictionary-tags.md`
