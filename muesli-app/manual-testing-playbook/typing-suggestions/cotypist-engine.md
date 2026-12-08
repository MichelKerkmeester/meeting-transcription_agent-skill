---
title: "MUE-162 -- Suggestion model"
description: "This scenario checks Suggestion model for MUE-162: the model chosen in the list becomes the active one in the list and in Settings while suggestions keep coming."
version: 1.0.0.0
---

# MUE-162 -- Suggestion model

---

## 1. OVERVIEW

The typeahead runs one local model at a time. This scenario checks that choosing another downloaded model moves the active badge and the **Model** row and that a suggestion still arrives afterwards. A switch that quietly left the old model in place would look the same on screen.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is open in a build that includes Cotypist.
- **Typeahead suggestions** is on.
- The models **Qwen 3.5 0.8B** and **Qwen 3.5 2B** are both downloaded and **Qwen 3.5 0.8B** is the selected one.
- TextEdit is open with an empty document.
- The **Privacy** switch in the **Timeline** filter bar is off.

- Feature ID: MUE-162
- Feature Name: Suggestion model
- Scenario Objective: Choosing the second downloaded model moves the active state in the model list and in Settings and suggestions still arrive.
- Exact Prompt: `I want to try the other typeahead model and check that the app still suggests words with it.`

### Exact Command Sequence

1. Open Muesli, click **Settings** in the sidebar, choose **Experimental** and scroll to the **Cotypist** section.
2. Read the **Model** row.
3. Click **Change** beside it.
4. Read the cards under the **Cotypist** category.
5. Click **Use for Cotypist** on the **Qwen 3.5 2B** card.
6. Read the two cards again.
7. Click **Settings** in the sidebar, choose **Experimental** and read the **Model** row.
8. Switch to TextEdit, click in the document and type `The Kestrelite frames cost ` with a space at the end.

### Expected Signals

- Step 2: the **Model** row shows the label **Qwen 3.5 0.8B**.
- Step 3: the window moves to **Models** with the **Cotypist** category selected.
- Step 4: **Qwen 3.5 0.8B** carries **Recommended** and **Cotypist Active**. **Qwen 3.5 2B** carries **Downloaded** and **Use for Cotypist**.
- Step 5: the **Qwen 3.5 2B** card takes the **Cotypist Active** badge.
- Step 6: **Qwen 3.5 0.8B** shows **Downloaded** with a **Use for Cotypist** button and no active badge.
- Step 7: the **Model** row shows **Qwen 3.5 2B**.
- Step 8: grey text appears after the caret within a few seconds.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the active badge and the **Model** row both move to **Qwen 3.5 2B** and a suggestion still appears when you type.
- FAIL when the active badge and the **Model** row do not both move to **Qwen 3.5 2B** or no suggestion appears after the switch.

### Failure Triage

1. Check that both cards carry **Downloaded** or **Cotypist Active** before the switch.
2. Check that **Typeahead suggestions** is still on and that the **Privacy** switch in **Timeline** is off.
3. Type one more word that ends with a space in TextEdit and wait three seconds.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the second model is not downloaded, so its card offers **Download** instead of **Use for Cotypist**.
- Undo: click **Change** in the **Model** row, click **Use for Cotypist** on the **Qwen 3.5 0.8B** card so the default model is selected again, then delete the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`typing-suggestions/cotypist-engine.md`](../../feature-catalog/typing-suggestions/cotypist-engine.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Typing suggestions
- Playbook ID: MUE-162
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `typing-suggestions/cotypist-engine.md`
