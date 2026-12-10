---
title: "MUE-130 -- Dictionary search, sort and filters"
description: "This scenario checks Dictionary search, sort and filters for MUE-130: search text, a sort picker and a replacement filter narrow and reorder the word list without changing the words."
version: 1.0.0.0
---

# MUE-130 -- Dictionary search, sort and filters

---

## 1. OVERVIEW

This scenario checks that the bar above the word list searches words and replacements, sorts the rows and filters by replacement. The two fixture words carry a replacement that holds `lantern`, so each control has something to show. No word, tag or setting of the user is changed.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No dictionary word is spelled `Velmoor` or `Kestrelite` and no other word or replacement contains `lantern`.
- The Dictionary screen shows no active filter and the tag picker reads **All tags**.

- Feature ID: MUE-130
- Feature Name: Dictionary search, sort and filters
- Scenario Objective: A search for `lantern` leaves the two fixture rows, the sort pickers order them in opposite ways and the replacement filter hides both until the filters are cleared.
- Exact Prompt: `I want to narrow my dictionary to a few words and change the order they appear in.`

### Exact Command Sequence

1. Open Muesli and click **Dictionary** in the sidebar.
2. Click **Add new**, type `Velmoor` into the **Word** field, type `lantern` into the **Replace with** field and click the button whose help text reads **Add word**.
3. Click **Add new** again, type `Kestrelite` into **Word**, type `lantern frame` into **Replace with** and click the button whose help text reads **Add word**.
4. Type `lantern` into the search field that reads **Search words and replacements**.
5. Choose **A to Z** in the **Sort** picker.
6. Choose **Z to A** in the same picker.
7. Choose **Plain words** in the replacement picker, which shows **All words**.
8. Click **Clear filters**.

### Expected Signals

- Step 2: a `Velmoor` row appears with `lantern` in its **Replace with** column.
- Step 3: a `Kestrelite` row appears with `lantern frame` in its **Replace with** column.
- Step 4: only the two fixture rows remain and the count at the right of the bar shows two visible words out of the total.
- Step 5: `Kestrelite` sits above `Velmoor`.
- Step 6: `Velmoor` sits above `Kestrelite`.
- Step 7: neither fixture row is shown, and **No words match** appears unless another word also matches.
- Step 8: every row returns, the search field is empty and the **Sort** picker still shows **Z to A**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the search leaves exactly the two fixture rows, the two sort choices order them in opposite ways, **Plain words** hides both and **Clear filters** brings the whole list back.
- FAIL when the search leaves a row without `lantern`, or both sort choices give the same order, or a fixture row survives **Plain words**, or **Clear filters** leaves the list narrowed.

### Failure Triage

1. Click **Clear filters** and check that both fixture rows are still in the list before trying again.
2. Check that no other word or replacement holds `lantern`, which would keep that word in the search result.
3. Open the tag picker and confirm that it reads **All tags**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a dictionary word already uses the spelling `Velmoor` and must stay.
- Undo: click **Clear filters**, select the `Velmoor` and `Kestrelite` rows with their checkboxes, click **Delete** in the selection bar and click **Delete** in the dialog.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/dictionary-search-sort.md`](../../feature-catalog/dictionary/dictionary-search-sort.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-130
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/dictionary-search-sort.md`
