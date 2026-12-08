---
title: "MUE-126 -- Matching threshold"
description: "This scenario checks Matching threshold for MUE-126: a typed percentage is clamped to the range the threshold control offers"
version: 1.0.0.0
---

# MUE-126 -- Matching threshold

---

## 1. OVERVIEW

This scenario checks the threshold cell of a dictionary word and the small popover behind it. Typed percentages above and below the range must each land on the nearest end of the range. The import message that reports adjusted thresholds is left out, because a dictionary exported by the app always holds values inside the range.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No word in the dictionary is spelled `Kestrelite`.

- Feature ID: MUE-126
- Feature Name: Matching threshold
- Scenario Objective: A typed `99` lands on `95`, a typed `10` lands on `70` and the saved word shows the percentage that was kept.
- Exact Prompt: `I want to set how close a word has to be before my dictionary replaces it.`

### Exact Command Sequence

1. Click **Dictionary** in the sidebar.
2. Click **Add new**, then click the cell in the new row that reads `85%` and whose help text reads **Matching threshold**.
3. Type `99` into the field beside the **Threshold** caption and press Return.
4. Type `10` into the same field and press Return.
5. Type `90` into the same field, press Return and click outside the popover.
6. Type `Kestrelite` into the **Word** field and click the button whose help text reads **Add word**.
7. Open the popup that reads **Any threshold** and choose **Strict, above 85%**.

### Expected Signals

- Step 2: a popover opens with the **Threshold** caption, a field reading `85`, a slider and the two ends `70%` and `95%`.
- Step 3: the field shows `95` and the slider handle sits at the right end.
- Step 4: the field shows `70` and the slider handle sits at the left end.
- Step 5: the field shows `90`.
- Step 6: a row for `Kestrelite` appears and its threshold cell reads `90%`.
- Step 7: the `Kestrelite` row stays in the list, next to any word of yours with a threshold above 85%.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when typing `99` leaves `95` in the field, typing `10` leaves `70` and the saved row shows `90%`.
- FAIL when a typed percentage stays in the field above `95` or below `70` or the saved row shows a percentage outside that range.

### Failure Triage

1. Open the threshold popover on the `Kestrelite` row and check that its field matches the row cell.
2. Choose **Default, 85%** in the threshold popup and check that the row disappears, then choose **Strict, above 85%** again.
3. Set the value with the slider instead of the field and check that the field and the row cell keep the same whole percentage.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a word spelled `Kestrelite` already exists and must stay.
- Undo: Open the threshold popover on the `Kestrelite` row, type `85`, click the button whose help text reads **Save word**, then click the trash button whose help text reads **Delete word**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/matching-threshold.md`](../../feature-catalog/dictionary/matching-threshold.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-126
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/matching-threshold.md`
