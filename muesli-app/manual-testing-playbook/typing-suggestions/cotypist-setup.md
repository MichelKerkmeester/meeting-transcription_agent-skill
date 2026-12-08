---
title: "MUE-163 -- Add the Cotypist input source"
description: "This scenario checks Add the Cotypist input source for MUE-163: the switch opens a floating guide, macOS gets the input source and Cotypist turns on by itself."
version: 1.0.0.0
---

# MUE-163 -- Add the Cotypist input source

---

## 1. OVERVIEW

This scenario checks the first run of Cotypist on a Mac that does not have its input source yet. It covers the switch, the floating guide beside System Settings and the moment setup completes. No suggestion can appear until that input source exists and is selected.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is open in a build that includes Cotypist.
- The typeahead model is already downloaded.
- **Typeahead suggestions** is off and the Cotypist input source is not in the input source list of System Settings.
- TextEdit is open with an empty document.
- The **Privacy** switch in the **Timeline** filter bar is off.

- Feature ID: MUE-163
- Feature Name: Add the Cotypist input source
- Scenario Objective: Turning the switch on opens the setup guide and adding the input source finishes setup without another click.
- Exact Prompt: `I want to add the Cotypist input source so the suggestions start working on this Mac.`

### Exact Command Sequence

1. Open **Settings…** from the app menu, choose **Experimental** and scroll to the **Cotypist** section.
2. Turn the **Typeahead suggestions** switch on. If an alert titled **Setting could not be changed** asks you to add the input source in Keyboard settings, click **OK** and go on.
3. Watch System Settings and the screen beside it.
4. Read the **Typeahead suggestions** row and the button under it.
5. In System Settings, beside the list of input sources, click **Edit…**, then **+**, then **English**.
6. Choose the entry that ends in Cotypist and click **Add**.
7. Wait a moment and watch the panel and the **Cotypist** section.
8. Switch to TextEdit, click in the document and type `The lanterns hang on the ` with a space at the end.

### Expected Signals

- Step 1: the **Cotypist** section shows with the **Typeahead suggestions** switch off.
- Step 3: System Settings comes to the front on its keyboard pane and a floating panel titled **Turn on Cotypist** appears beside its window while that window is in front.
- Step 4: the switch is back off and a **Show setup guide** button shows under the row.
- Step 6: the entry shows in the input source list.
- Step 7: the panel closes by itself, the switch turns on and the key hints name **Tab** for **Accept** and Option-Right for **Accept one word**.
- Step 8: grey text appears after the caret a moment after the space.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the switch opens the guide, adding the input source finishes setup without another click and typing afterwards shows grey text.
- FAIL when no panel appears beside System Settings or the switch stays off after the input source is added or typing shows no grey text once the switch reads on.

### Failure Triage

1. Bring the System Settings window to the front, because the panel shows only while that window is in front.
2. Look in the input source list for the entry. If the list is empty, click another language and **English** again.
3. If the entry is still missing, log out and back in, then turn **Typeahead suggestions** on again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example macOS lists the new input source only after a log out and back in.
- Undo: turn **Typeahead suggestions** off, which puts the previous input source back, then remove the Cotypist entry from the input source list in System Settings.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`typing-suggestions/cotypist-setup.md`](../../feature-catalog/typing-suggestions/cotypist-setup.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Typing suggestions
- Playbook ID: MUE-163
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `typing-suggestions/cotypist-setup.md`
