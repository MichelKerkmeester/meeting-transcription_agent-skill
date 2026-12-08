---
title: "MUE-008 -- Custom paste shortcut"
description: "This scenario checks Custom paste shortcut for MUE-008: a recorded chord is saved as the paste shortcut and muesli pastes dictated text with it."
version: 1.0.0.0
---

# MUE-008 -- Custom paste shortcut

---

## 1. OVERVIEW

This scenario checks that the paste shortcut control records a chord and keeps it as the saved paste shortcut. The saved chord is what muesli sends to the frontmost app when it pastes dictated text. A dictation at the end shows that the saved chord still pastes.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Muesli is installed and open.
- A local dictation model is downloaded and selected. A short test dictation already works.
- Microphone, Accessibility and Input Monitoring are granted.
- The **Paste shortcut** row reads **Automatic (⌘V)**.

- Feature ID: MUE-008
- Feature Name: Custom paste shortcut
- Scenario Objective: A recorded Command and V chord replaces the automatic paste shortcut and a dictated word still lands in the document.
- Exact Prompt: `I want muesli to paste with a shortcut I record myself.`

### Exact Command Sequence

1. Press Command and comma to open **Settings**.
2. Choose **Dictations** and scroll to the **Advanced** section.
3. Note the value in the **Paste shortcut** row. It reads **Automatic (⌘V)**.
4. Open that pop-up and choose **Record custom shortcut…**.
5. Press and hold Command, press V, then release both keys.
6. Open the pop-up again and read its entries.
7. Open TextEdit, click in a new document, hold your dictation key and say `lantern`, then release.

### Expected Signals

- Step 3: the row reads **Automatic (⌘V)**.
- Step 4: the caption under the row reads **Press a modifier + key. Escape cancels.** and a **Cancel** button shows beside the pop-up.
- Step 5: the caption changes to **Release the keys to save.** while the chord is down, then goes away and the pop-up reads `⌘V` in place of **Automatic (⌘V)**.
- Step 6: the entries are **Automatic (⌘V)**, `⌘V` and **Record custom shortcut…**.
- Step 7: `lantern` appears in the document.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the recorded chord shows as `⌘V` in the **Paste shortcut** row after the pop-up is reopened and the dictated word lands in the document.
- FAIL when the row falls back to **Automatic (⌘V)**, when `⌘V` is missing from the pop-up after the recording, or when no text appears after the dictation.

### Failure Triage

1. Record the chord once more and check that the caption reaches **Release the keys to save.** before you let go of the keys.
2. Quit and reopen muesli, then read the **Paste shortcut** row again.
3. Choose **Automatic (⌘V)** and dictate once, to see whether the app you dictate into pastes at all.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no dictation model is downloaded yet.
- Undo: Open the pop-up and choose **Automatic (⌘V)**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/custom-paste-shortcut.md`](../../feature-catalog/dictation/custom-paste-shortcut.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-008
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/custom-paste-shortcut.md`
