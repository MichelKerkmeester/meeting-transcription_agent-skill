---
title: "MUE-161 -- Inline typing suggestions"
description: "This scenario checks Inline typing suggestions for MUE-161: grey text offers the next words after the caret and a Tab press takes all of it."
version: 1.0.0.0
---

# MUE-161 -- Inline typing suggestions

---

## 1. OVERVIEW

This scenario checks that a suggestion appears as grey text after the caret while you type in another app, that Tab takes all of it and that Option-Right takes one word. The ghost is the only part of the feature you see before the text is inserted. An accepted suggestion also has to reach the timeline.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is open in a build that includes Cotypist, so the **Cotypist** section shows in Settings.
- **Typeahead suggestions** is on and its typeahead model is downloaded.
- **Suggestion length** is **Up to a sentence** and **How often to suggest** is **Balanced**.
- TextEdit is open with an empty document.
- The **Privacy** switch in the **Timeline** filter bar is off.

- Feature ID: MUE-161
- Feature Name: Inline typing suggestions
- Scenario Objective: A suggestion shows as grey text after the caret, Tab inserts all of it and Option-Right inserts one word.
- Exact Prompt: `I want the app to offer the rest of my sentence while I type and take it with one key.`

### Exact Command Sequence

1. Open Muesli, click **Settings** in the sidebar, choose **Experimental** and scroll to the **Cotypist** section.
2. Switch to TextEdit, click in the document and type `The lanterns hang on the north path ` with a space at the end.
3. Wait two seconds, then press Tab once.
4. Type `We keep the Kestrelite frames and `, wait for the grey text, then press Option-Right once.
5. Type the letter `s` and wait a moment.
6. Open Muesli, click **Timeline** in the sidebar and set the picker beside the search field, which shows **All activity**, to **Cotypist**.

### Expected Signals

- Step 1: the **Typeahead suggestions** row shows **Suggests the next words as you type, in any app.** and the key hints name **Tab** for **Accept** and Option-Right for **Accept one word**.
- Step 2: grey text appears after the caret a moment after the space.
- Step 3: the grey text becomes ordinary text in the document and no grey text is left.
- Step 4: grey text appears again and Option-Right turns only its first word into ordinary text while any other words stay grey.
- Step 5: the old grey text is gone and the letter `s` stands at the caret. About half a second later new grey text may offer the rest of the half-typed word, because **Finish half-typed words** is on by default.
- Step 6: a row with the **COTYPIST** badge shows the sentence you were writing, with the accepted words in bold.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when grey text follows the caret after a space, Tab inserts all of it, Option-Right inserts one word, a typed letter replaces what is left and the **Timeline** shows the accepted words under a **COTYPIST** badge.
- FAIL when no grey text appears after the space or Tab leaves the suggestion out of the document or the **Timeline** shows no row for the accepted words.

### Failure Triage

1. Check that **Typeahead suggestions** is still on and that the **Privacy** switch in **Timeline** is off.
2. Click in the TextEdit document and type one more word that ends with a space, then wait two seconds.
3. If another app with a text field shows grey text and TextEdit does not, note the app you tested.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no typeahead model is downloaded yet, so the app has nothing to suggest with.
- Undo: delete the TextEdit document without saving, then in **Timeline** hover the new row and click the button whose help reads **Remove from timeline**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`typing-suggestions/cotypist-suggestions.md`](../../feature-catalog/typing-suggestions/cotypist-suggestions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Typing suggestions
- Playbook ID: MUE-161
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `typing-suggestions/cotypist-suggestions.md`
