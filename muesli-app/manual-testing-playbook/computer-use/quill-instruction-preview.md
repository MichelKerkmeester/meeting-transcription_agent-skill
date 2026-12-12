---
title: "MUE-174 -- Quill instruction preview"
description: "This scenario checks Quill instruction preview for MUE-174: the spoken instruction shows under the top indicator while the rewrite still runs and still lands in the selected text."
version: 1.0.0.0
---

# MUE-174 -- Quill instruction preview

---

## 1. OVERVIEW

This scenario checks that the words Quill heard appear under the indicator while the rewrite is still running. It then checks that the same rewrite reaches the selected sentence. The preview is display only, so the sentence must hold the rewritten text and never the preview text. The preview deadline and the rule that a late transcript is dropped both need a slow transcription, so they are not forced here.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Muesli is installed and open.
- A Gemma 4 model is downloaded on the **Models** page and a dictation model is downloaded and selected.
- **Rewrite selected text** is on in the **Quill** section of **Settings** under **Experimental**.
- **Microphone** and **Accessibility** are granted for Muesli in System Settings.
- TextEdit holds no document with unsaved work.

- Feature ID: MUE-174
- Feature Name: Quill instruction preview
- Scenario Objective: The spoken instruction appears under the indicator before the result and the rewrite then lands in the highlighted sentence, so the display never blocks or replaces the edit.
- Exact Prompt: `I want to see what muesli heard while it is still working on my spoken request.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, choose **Experimental** and check that the switch in the **Rewrite selected text** row is on.
2. Click **Shortcuts** in the sidebar and note the key shown beside **Quill**.
3. Open TextEdit, press Command and N and type `We keep the Kestrelite frames and drop the painted glass.`
4. Select that sentence with Command and A.
5. Hold the Quill key, say `replace the word painted with varnished and keep every other word exactly as it is` and release the key.
6. Watch the indicator at the top of the screen while the request runs.
7. Wait for the **Quill** panel to appear, then read the sentence in the document and the panel.

### Expected Signals

- Step 5: the indicator names **Quill** and shows **Listening…** while the key is held.
- Step 6: the indicator shows **Parsing instruction**.
- Step 6: your spoken instruction appears in that indicator before any rewritten sentence appears in the document.
- Step 7: the sentence holds `varnished` where `painted` was while `Kestrelite`, `frames` and `glass` stay unchanged.
- Step 7: the **Quill** panel shows **Paste dispatched to the captured field.** and the document holds no copy of the instruction text.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the spoken instruction appears in the indicator while the request runs and the highlighted sentence is then replaced by the rewrite, with no instruction text left in the document.
- FAIL when no instruction text ever appears in the indicator, the sentence is left unchanged, the instruction text is pasted into the document or the app reports a model or permission problem instead of a result.

### Failure Triage

1. Repeat step 5 with a shorter instruction. A preview that appears for a short phrase but not for a long one points at the preview deadline rather than at the rewrite.
2. Read the **Quill** panel first. A panel with a result and an unchanged selection means only the paste failed. The preview was never the cause.
3. Open **Models** and confirm that the Gemma 4 model and the dictation model are both on disk.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Gemma 4 model is downloaded.
- Undo: close the TextEdit document without saving. On **Dictations**, select the new row with the **Quill** tag, press Control-X and confirm with **Delete**. Close the **Quill** panel with **New conversation** if it is still open.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`computer-use/quill-instruction-preview.md`](../../feature-catalog/computer-use/quill-instruction-preview.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Computer use
- Playbook ID: MUE-174
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `computer-use/quill-instruction-preview.md`
