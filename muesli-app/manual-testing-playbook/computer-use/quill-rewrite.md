---
title: "MUE-172 -- Quill rewrites selected text"
description: "This scenario checks Quill rewrites selected text for MUE-172: one spoken instruction replaces the highlighted fixture sentence in place and a new history row records the result."
version: 1.0.0.0
---

# MUE-172 -- Quill rewrites selected text

---

## 1. OVERVIEW

This scenario checks that a spoken instruction reaches the writing model with the highlighted sentence and that exactly one replacement lands in the text field. It runs on a local Gemma writing model, so no account is needed and the whole result is visible in TextEdit. The history row is checked because it proves the answer was kept even when a paste is refused.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Muesli is installed and open.
- A Gemma 4 model is downloaded on the **Models** page.
- **Rewrite selected text** is on in the **Quill** section of **Settings** under **Experimental**.
- **Writing model source** reads **Local Models** and **Writing model** names a downloaded Gemma 4 model.
- **Accessibility** and **Microphone** are granted for Muesli in System Settings.
- TextEdit holds no document with unsaved work.
- The **Dictations** page shows no row with the text `We keep the Kestrelite frames and drop the painted glass.`

- Feature ID: MUE-172
- Feature Name: Quill rewrites selected text
- Scenario Objective: A spoken instruction replaces one highlighted fixture sentence with a version that holds `varnished` while the untouched words `Kestrelite` and `glass` survive and a new row with the **Quill** tag records the rewrite.
- Exact Prompt: `I want to select a sentence in my document and tell muesli to swap one word in it.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, choose **Experimental** and find the **Quill** section.
2. Read the **Rewrite selected text** row and the **Writing model source** row.
3. Click **Shortcuts** in the sidebar and note the key shown beside **Quill**.
4. Open TextEdit, press Command and N and type `We keep the Kestrelite frames and drop the painted glass.`
5. Select that sentence with Command and A.
6. Hold the Quill key, say `replace the word painted with varnished` and release the key.
7. Wait for the **Quill** panel to appear and read the sentence in the document.
8. Click **Dictations** in the sidebar and read the top row.

### Expected Signals

- Step 2: the switch in the **Rewrite selected text** row is on and **Writing model source** reads **Local Models**.
- Step 6: the indicator names **Quill** and shows **Listening…** while the key is held.
- Step 6: after the release the indicator shows **Parsing instruction** and then your spoken words.
- Step 7: the sentence now holds `varnished` where `painted` was and keeps `Kestrelite` and `glass`.
- Step 7: the **Quill** panel shows **Paste dispatched to the captured field.**
- Step 8: the top row carries the **Quill** tag and its text is the rewritten sentence.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when one highlighted sentence is replaced in place by a version that holds `varnished` and still holds `Kestrelite` and `glass` while a new row with the **Quill** tag shows the rewritten sentence.
- FAIL when the sentence is left as it was, the answer appears as a reply without replacing the text, a word the instruction did not touch is lost or the app reports a model or permission problem instead of a result.

### Failure Triage

1. Open **Settings**, choose **Experimental** and check that **Writing model source** is **Local Models** and that **Models** shows the Gemma 4 model as downloaded.
2. Select the sentence again and hold the Quill key. If the indicator never shows your words, the microphone or the dictation model is the cause and not the writing model.
3. Open **Dictations** and read the row with the **Quill** tag. A stored rewritten sentence there means the write worked and only the paste into TextEdit was refused.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Gemma 4 model is downloaded.
- Undo: close the TextEdit document without saving. On **Dictations**, select the new row with the **Quill** tag, press Control-X and confirm with **Delete**. Dismiss the **Quill** panel with **New conversation** if it is still open.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`computer-use/quill-rewrite.md`](../../feature-catalog/computer-use/quill-rewrite.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Computer use
- Playbook ID: MUE-172
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `computer-use/quill-rewrite.md`
