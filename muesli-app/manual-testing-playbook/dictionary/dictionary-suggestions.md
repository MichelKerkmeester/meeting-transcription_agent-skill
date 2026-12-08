---
title: "MUE-129 -- Word suggestions from corrections"
description: "This scenario checks Word suggestions from corrections for MUE-129: a word fixed right after a dictation is offered on a small card and then stored as the newest dictionary entry."
version: 1.0.0.0
---

# MUE-129 -- Word suggestions from corrections

---

## 1. OVERVIEW

This scenario checks that muesli offers the correction a tester makes right after a dictation and that accepting it adds the pair to the dictionary. The accepted entry must carry an added date, so it lands first under **Recently added**. The permission alert is not part of this run and Accessibility access is assumed.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission, model-download

Preconditions:
- Muesli is installed and open.
- Accessibility access is granted to muesli in the macOS privacy settings.
- A dictation model is downloaded and dictation into another app already works.
- **Privacy mode** is off.
- No search text and no filter is active on the **Dictionary** page.
- No dictionary word is spelled `Velmoor`.

- Feature ID: MUE-129
- Feature Name: Word suggestions from corrections
- Scenario Objective: A correction made after one dictation shows on the card and in **Suggested Corrections**, and **Add correction** stores it as the newest word.
- Exact Prompt: `I want muesli to notice the word I keep fixing after a dictation and add it to my dictionary in one click.`

### Exact Command Sequence

1. Open Muesli and click **Dictionary** in the sidebar.
2. Note whether the **Dictionary suggestions** switch is on and switch it on if it is off.
3. Open TextEdit, make a new document and click in it.
4. Use your dictation shortcut, say `We keep the Velmoor lanterns` and end the dictation.
5. In TextEdit, correct the word muesli wrote for `Velmoor` so the sentence reads `We keep the Velmoor lanterns`.
6. Watch for the card near the recording indicator and wait until it fades.
7. Return to Muesli, click **Dictionary**, choose **Recently added** in the **Sort** picker and click **Add correction** in the **Suggested Corrections** section.

### Expected Signals

- Step 2: the switch shows on.
- Step 4: the dictated sentence appears in the TextEdit document.
- Step 6: a small card titled **Add correction?** shows the text muesli heard and `Velmoor`, with **Add** and **Ignore**, then fades after a short countdown.
- Step 7: the accepted pair leaves the **Suggested Corrections** section and a new word list row holds `Velmoor` in its **Replace** column at the top of the list.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the card offers the corrected pair, the section lists that pair and **Add correction** leaves a new row with `Velmoor` in **Replace** at the top of **Recently added**.
- FAIL when no card appears after the correction, or the pair is missing from **Suggested Corrections**, or the accepted row is absent, or that row does not sort as the newest word.

### Failure Triage

1. Check that the **Dictionary suggestions** switch still shows on.
2. Dictate one more sentence that contains `Velmoor` and fix the word within 45 seconds of the dictation ending, then watch for the card.
3. Check that the pair is not already a dictionary word, because a stored word suppresses the offer.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Accessibility access is not granted to muesli.
- Undo: click the checkbox of the new row, click **Delete** in the selection bar and click **Delete** in the dialog, then click **Dismiss correction** if the pair is still listed and switch **Dictionary suggestions** off if it was off before step 2.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictionary/dictionary-suggestions.md`](../../feature-catalog/dictionary/dictionary-suggestions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictionary
- Playbook ID: MUE-129
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictionary/dictionary-suggestions.md`
