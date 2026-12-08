---
title: "MUE-006 -- Watch text appear"
description: "This scenario checks Watch text appear for MUE-006: with the switch on, committed words land in the focused app while the user speaks and the final transcript replaces them."
version: 1.0.0.0
---

# MUE-006 -- Watch text appear

---

## 1. OVERVIEW

This scenario checks the buffered live preview. It turns the switch on in **Dictations**, starts a hands-free take in TextEdit and watches for words before the take stops. It matters because the preview must never leave duplicated or stale words behind.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- Muesli was set up so that dictation goes to the frontmost app and not to a voice note.
- The fixture script from the root playbook is at hand to read aloud.
- In **Dictations**, **Provider** is **Local** and **Dictation model** is **Parakeet Unified**, which is downloaded from **Models**.
- Microphone, Accessibility and Input Monitoring are granted to muesli.
- The switch in the **Dictation** section of **Shortcuts** is on, the switch in the **Hands-Free Mode** section is on and the shortcut badge shows `Right ⌥`.
- The switch for **Watch text appear during hands-free mode** is off.

- Feature ID: MUE-006
- Feature Name: Watch text appear
- Scenario Objective: Committed words appear in TextEdit while the user speaks and the final transcript replaces them without duplicates.
- Exact Prompt: `I want to see words arrive while I speak so I know the dictation is working.`

### Exact Command Sequence

1. Open **Settings** in the sidebar and choose **Dictations**.
2. Find the **Watch text appear during hands-free mode** row in the **Speech Recognition** section and read its switch.
3. Turn the switch on.
4. Open TextEdit, make a new document and click in it.
5. Tap the right Option key twice in quick succession and let go after each tap.
6. Say "The budget first. We have four hundred and twenty tokens left for the Velmoor lanterns" and watch the document while you speak.
7. Tap the right Option key once, then read the document again after a moment.

### Expected Signals

- Step 2: the row sits under **Dictation model** inside **Speech Recognition** and its switch is off.
- Step 3: the switch turns on.
- Step 5: the recording indicator appears with a moving waveform.
- Step 6: words appear in the document while you speak, before you stop.
- Step 7: the document holds the finished sentence once, with no leftover preview words beside it.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when words appear in the document before the take stops and the final transcript replaces them without duplicates.
- FAIL when nothing appears until the stop or the document keeps extra preview words next to the final transcript.

### Failure Triage

1. Read the **Dictation model** row: the switch row is hidden unless the model is a Parakeet, Whisper or Bodhan model.
2. Click in the TextEdit document before the double tap: live insertion needs a focused editor.
3. Open **Dictations** and read the saved take to see the transcript the app produced.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the selected model cannot show live text.
- Undo: turn the switch for **Watch text appear during hands-free mode** off. On **Dictations**, hover the new row, click the trash button whose help reads **Delete dictation** and confirm **Delete**. Close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/buffered-live-preview.md`](../../feature-catalog/dictation/buffered-live-preview.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-006
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/buffered-live-preview.md`
