---
title: "MUE-020 -- Models page"
description: "This scenario checks Models page for MUE-020: the screen lists its categories and gives every model card a download, a selection or a delete action."
version: 1.0.0.0
---

# MUE-020 -- Models page

---

## 1. OVERVIEW

This scenario checks the screen where a model is installed, compared and chosen. It walks the category control, reads the cards that each category shows and opens one delete confirmation to see that it asks before it removes anything. The list of unavailable downloads appears only when a model installed for a newer macOS runs on an older one, which you cannot create from the app, so the scenario checks the cards and the categories and leaves that list alone.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open on macOS 15 or later.
- Parakeet Unified is the active dictation model and it is downloaded.
- Whisper Small Multilingual is downloaded and Parakeet v3 is not downloaded.
- No model download and no model delete is running.

- Feature ID: MUE-020
- Feature Name: Models page
- Scenario Objective: The category control switches the model list and a delete action asks for confirmation before it removes a downloaded model.
- Exact Prompt: `I want to see the models muesli offers, switch between the categories and check what each card lets me do.`

### Exact Command Sequence

1. Click **Models** in the sidebar.
2. Click **Dictation** in the category buttons.
3. Open the **Variant** menu on the **Parakeet Family** card, read its entries, then choose **Parakeet v3**.
4. Click **Live Meetings** and find the **Live meetings** section.
5. Click **Cleanup** and find the **Cleanup** section.
6. Click **Quill** and find the **Quill** section.
7. Click **Dictation**.
8. Click the trash button on the **Whisper** card, then click **Cancel** in the alert.

### Expected Signals

- Step 1: the window shows **Models** at the top and a row of category buttons.
- Step 2: **Dictation** is selected and the **Parakeet Family** and **Whisper** cards show.
- Step 3: the menu lists **Parakeet Unified**, **Parakeet v3**, **Parakeet Redux** and **Parakeet v2**. The card's size and description change to the **Parakeet v3** ones and it offers a **Download** button.
- Step 4: the **Live meetings** section shows at least one card with a download or selection action.
- Step 5: the **Cleanup** section lists cleanup models with a download or a selection action.
- Step 6: the **Quill** section appears with at least one model card.
- Step 7: the **Parakeet Family** and **Whisper** cards show again.
- Step 8: an alert appears with **Delete** and **Cancel**. **Cancel** closes it and the **Whisper** card still reads **Downloaded**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the category buttons switch the content, the **Parakeet Family** menu lists its four variants and cancelling the **Whisper** delete confirmation leaves the card unchanged.
- FAIL when a category shows no content or a card offers no action at all. It also fails when **Cancel** removes the model from the card.

### Failure Triage

1. Check that no download or delete is already running, then open **Models** again.
2. Quit and reopen Muesli and read the same card once more.
3. Check whether the **Whisper** card shows a failure line in place of its buttons.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example only one dictation model is downloaded, so no card offers a delete action.
- Undo: Nothing to undo. The run opens menus and cancels a confirmation without changing a setting or a file.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcription-models/models-page.md`](../../feature-catalog/transcription-models/models-page.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcription models
- Playbook ID: MUE-020
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcription-models/models-page.md`
