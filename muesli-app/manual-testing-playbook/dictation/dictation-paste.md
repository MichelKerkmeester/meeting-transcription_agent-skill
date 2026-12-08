---
title: "MUE-007 -- Insert dictated text"
description: "This scenario checks Insert dictated text for MUE-007: the finished transcript lands at the cursor in the focused app and the clipboard keeps what it held before."
version: 1.0.0.0
---

# MUE-007 -- Insert dictated text

---

## 1. OVERVIEW

This scenario checks the paste step of a dictation. The app must stage the transcript on the clipboard, paste it into the frontmost app and put the previous clipboard back, because a lost clipboard costs the user whatever they copied before.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- Muesli was set up so that dictation goes to the frontmost app and not to a voice note.
- The fixture script from the root playbook is at hand to read aloud.
- A local dictation model is downloaded and selected in **Dictations**.
- Microphone, Accessibility and Input Monitoring are granted to muesli.
- **Paste shortcut** in the **Advanced** section of **Dictations** shows **Automatic (⌘V)**.
- The switch in the **Dictation** section of **Shortcuts** is on, the **Recording mode** menu shows **Hold to talk** and the shortcut badge shows `Right ⌥`.

- Feature ID: MUE-007
- Feature Name: Insert dictated text
- Scenario Objective: The finished transcript lands at the cursor and the copied word is still on the clipboard afterwards.
- Exact Prompt: `I copied a word before dictating and I want my clipboard back after the sentence is inserted.`

### Exact Command Sequence

1. Open TextEdit, make a new document, type `lantern` and press Return.
2. Select the word `lantern` and press Command-C.
3. Click at the start of the empty second line.
4. Hold the right Option key, say "The Kestrelite frames cost three hundred" and release the key.
5. Wait until the sentence appears and two more seconds pass.
6. Press Command-V.

### Expected Signals

- Step 2: the word is copied and the document still shows `lantern` once.
- Step 4: the floating recording indicator shows a moving waveform while the key is held.
- Step 5: the spoken sentence appears on the second line at the cursor.
- Step 6: `lantern` appears at the cursor, so the clipboard holds the copied word and not the transcript.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the transcript lands at the cursor and Command-V still pastes `lantern` afterwards.
- FAIL when no transcript appears, the transcript lands away from the cursor or Command-V pastes the transcript instead of `lantern`.

### Failure Triage

1. Copy and paste `lantern` once before the take to prove the paste chord works in TextEdit.
2. Repeat step 6 after ten seconds: the clipboard is restored shortly after the paste, so an early press can still see the transcript.
3. Open **Dictations** and check the saved take to see whether the failure is in transcription or in delivery.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Accessibility is not granted so no paste is sent.
- Undo: nothing to undo in settings. On **Dictations**, hover the new row, click the trash button whose help reads **Delete dictation** and confirm **Delete**. Close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/dictation-paste.md`](../../feature-catalog/dictation/dictation-paste.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-007
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/dictation-paste.md`
