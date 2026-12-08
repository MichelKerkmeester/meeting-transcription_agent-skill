---
title: "MUE-124 -- Dictionary screen"
description: "This scenario checks Dictionary screen for MUE-124: adding two words then sorting, searching and filtering the list"
version: 1.0.0.0
---

# MUE-124 -- Dictionary screen

---

## 1. OVERVIEW

This scenario checks the **Dictionary** page: the two fields of a saved word, the tags cell and the bar that holds the sort popup, the search field and the filters. The count label at the right end of that bar is the quickest way to see whether a filter narrowed the list. Sorting, filtering and that count label are what this fork changed on this page.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No word in the dictionary is spelled `vel more` and no word is spelled `Kestrelite`.
- The **Dictionary suggestions** switch on the **Dictionary** page is off.

- Feature ID: MUE-124
- Feature Name: Dictionary screen
- Scenario Objective: Two words added on the **Dictionary** page can be tagged, sorted, searched and filtered while the count label follows each change.
- Exact Prompt: `I want to sort and filter my dictionary so I can find one word quickly.`

### Exact Command Sequence

1. Click **Dictionary** in the sidebar.
2. Click **Add new**, type `Kestrelite` into the **Word** field and click the button whose help text reads **Add word**.
3. Click **Add new** again, type `vel more` into the **Word** field, type `Velmoor` into the **Replace with** field and click the button whose help text reads **Add word**.
4. In the row of `vel more`, click the cell under **Tags**, whose help text reads **Edit tags**, type `lantern` into the **New tag** field and press Return. Then click outside the editor.
5. Open the **Sort** popup and choose **Oldest first**.
6. Type `Kestr` into the **Search words and replacements** field.
7. Click **Clear filters**.
8. Open the popup that reads **All tags** and choose `lantern (1)`.

### Expected Signals

- Step 2: a row for `Kestrelite` appears and the filter bar above the column headers counts the words. Note that count. A new install already lists the word `muesli`.
- Step 3: a second row for `vel more` appears with `Velmoor` in its **Replace with** cell and the count label is one higher than after step 2. This is your total.
- Step 4: a `lantern` chip shows in the **Tags** cell of the `vel more` row and the tag popup lists `lantern (1)`.
- Step 5: the `Kestrelite` row moves above the `vel more` row.
- Step 6: only the `Kestrelite` row is listed, the count label reads `1 of <total> words` and a **Clear filters** button appears.
- Step 7: every word is listed again and the count label reads your total.
- Step 8: only the `vel more` row is listed with the `lantern` chip and the count label reads `1 of <total> words`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when both rows carry the text you typed with the `lantern` tag on the `vel more` row and each of the sort, search and tag controls changes the list as listed.
- FAIL when a row is missing after a step, the count label names a number that does not match the rows on screen or the sort, search or tag control leaves the list unchanged.

### Failure Triage

1. Click **Clear filters** and check that both rows are listed again.
2. Quit and reopen Muesli, open **Dictionary** and check that both rows and the `lantern` chip are still there.
3. Check that no other word in the dictionary carries the `lantern` tag, which would make the tag filter list more than one row.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a word spelled `vel more` or `Kestrelite` already exists and must stay.
- Undo: Click **Clear filters**, tick the row checkbox of both rows you added, click **Delete** in the filter bar and confirm the dialog with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/dictionary-screen.md`](../../feature-catalog/dictionary/dictionary-screen.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-124
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/dictionary-screen.md`
