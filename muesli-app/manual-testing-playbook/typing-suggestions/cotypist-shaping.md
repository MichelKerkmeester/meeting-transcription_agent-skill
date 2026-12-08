---
title: "MUE-165 -- Suggestion length and frequency"
description: "This scenario checks Suggestion length and frequency for MUE-165: the length and frequency settings shape the ghost and the pause switch stops mid-word suggestions."
version: 1.0.0.0
---

# MUE-165 -- Suggestion length and frequency

---

## 1. OVERVIEW

Two settings shape every suggestion and a third allows one inside a half-typed word. This scenario checks the one-word cap, a longer suggestion, the frequency value and the pause row. The same model reads very differently under each setting, so a setting that does not reach the next keystroke is easy to miss.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is open in a build that includes Cotypist.
- **Typeahead suggestions** is on and its typeahead model is downloaded.
- **Suggestion length** is **Up to a sentence**, **How often to suggest** is **Balanced** and **Finish half-typed words** is on.
- TextEdit is open with an empty document.
- The **Privacy** switch in the **Timeline** filter bar is off.

- Feature ID: MUE-165
- Feature Name: Suggestion length and frequency
- Scenario Objective: The length setting caps the ghost at one word or lets it grow past it and the pause switch stops suggestions inside a word.
- Exact Prompt: `I want to choose how long the suggestions are and how often they appear.`

### Exact Command Sequence

1. Open **Settings…** from the app menu, choose **Experimental**, scroll to the **Cotypist** section and read the values of **Suggestion length**, **How often to suggest** and **Finish half-typed words**.
2. Set **Suggestion length** to **One word**.
3. Switch to TextEdit, click in the document and type `We keep the Kestrelite frames and ` with a space at the end.
4. Back in Muesli, set **Suggestion length** to **Up to a sentence**.
5. In TextEdit, press Return, type `We keep the Kestrelite frames and ` again and wait two seconds.
6. Back in Muesli, drag **How often to suggest** to **Fewer, more accurate**.
7. Turn **Finish half-typed words** off and read the rows under it.
8. In TextEdit, press Return, type `Thank you for the `, wait for the grey text, then type `Velm` and pause for two seconds.

### Expected Signals

- Step 1: the rows show the values noted, with **Pause before completing** under **Finish half-typed words**.
- Step 2: the **Suggestion length** row reads **One word**.
- Step 3: the grey text after the caret is a single word with no space in it.
- Step 4: the **Suggestion length** row reads **Up to a sentence**.
- Step 5: the grey text grows past the first word within a couple of seconds.
- Step 6: the **How often to suggest** row reads **Fewer, more accurate**.
- Step 7: the **Pause before completing** row is gone.
- Step 8: grey text appears after the space and no grey text follows `Velm` while it is left alone.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the ghost is one word under **One word**, grows past the first word under **Up to a sentence**, the frequency row keeps the value you set and **Finish half-typed words** off removes **Pause before completing** and stops the ghost inside a word.
- FAIL when the ghost holds more than one word under **One word** or it never grows past one word under **Up to a sentence** or the frequency row keeps its old value or **Pause before completing** stays visible or grey text appears inside the half-typed word.

### Failure Triage

1. Check that the rows still show the values you chose in steps 2, 4, 6 and 7.
2. In TextEdit, type a very common opener such as `Thank you for the ` and wait three seconds.
3. Check that **Typeahead suggestions** is on and that the **Privacy** switch in **Timeline** is off.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the typeahead model is not downloaded, so no grey text appears at any setting.
- Undo: set **Suggestion length** back to **Up to a sentence**, set **How often to suggest** back to **Balanced** and turn **Finish half-typed words** back on, then delete the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`typing-suggestions/cotypist-shaping.md`](../../feature-catalog/typing-suggestions/cotypist-shaping.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Typing suggestions
- Playbook ID: MUE-165
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `typing-suggestions/cotypist-shaping.md`
