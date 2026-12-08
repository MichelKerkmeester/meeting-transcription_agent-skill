---
title: "MUE-001 -- Dictation hotkey"
description: "This scenario checks Dictation hotkey for MUE-001: a shortcut recorded on the Shortcuts page starts and stops a dictation take in another app."
version: 1.0.0.0
---

# MUE-001 -- Dictation hotkey

---

## 1. OVERVIEW

This scenario checks that a shortcut recorded on the **Shortcuts** page starts and stops a dictation take in another app. It also checks that the **Activation delay** field keeps a typed value. A shortcut that only works inside muesli would leave dictation unusable where people actually write.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- Muesli was set up so that dictation goes to the frontmost app and not to a voice note.
- The fixture script from the root playbook is at hand to read aloud.
- A local dictation model is downloaded and selected in **Dictations**.
- Microphone, Accessibility and Input Monitoring are granted to muesli.
- The switch in the **Dictation** section of **Shortcuts** is on.
- The shortcut badge in **Shortcuts** shows `Right ⌥`, the **Recording mode** menu shows **Hold to talk** and the **Activation delay** field shows `250`.

- Feature ID: MUE-001
- Feature Name: Dictation hotkey
- Scenario Objective: A shortcut recorded on the Shortcuts page starts a take from another app, stops it on release and the typed delay stays saved.
- Exact Prompt: `I want to change my dictation shortcut and then use it in another app.`

### Exact Command Sequence

1. Open **Shortcuts** in the sidebar.
2. In the **Dictation** section, read the shortcut badge and the number in the **Activation delay** field.
3. Click **Change…**.
4. Press `Control`, `Option` and `D` together, then release all three keys.
5. Type `400` into the **Activation delay** field and press Return.
6. Open TextEdit, make a new document and click in it.
7. Hold `Control`, `Option` and `D` down and say "Then we keep the Kestrelite frames and drop the painted glass." Release all three keys after the sentence.
8. Wait for the text to appear in the document.

### Expected Signals

- Step 2: the badge shows `Right ⌥` and the field shows `250`.
- Step 3: the button reads **Press shortcut…** and a caption under **Dictation** reads **Press a modifier for Hold to talk, or a modifier + key for Toggle. Esc to cancel.**
- Step 4: the button shows **Saving…** and then **Change…** again. The badge shows `⌃⌥D`.
- Step 5: the field keeps `400`.
- Step 7: the floating recording indicator appears with a moving waveform while the keys are held.
- Step 8: the spoken sentence appears in the TextEdit document.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the new shortcut starts a take from TextEdit, the delay field keeps `400` and the sentence lands in the document.
- FAIL when the new combination starts no take, the sentence never lands in the document or the delay field falls back to `250`.

### Failure Triage

1. Reopen **Shortcuts** and check that the badge still shows `⌃⌥D` and the field still shows `400`.
2. Check that the switch in the **Dictation** section is on and that Microphone, Accessibility and Input Monitoring are granted to muesli.
3. Check in the macOS Keyboard settings that no other app has claimed the same keys.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no local dictation model is downloaded.
- Undo: click **Change…**, press the right Option key alone and release it, then type `250` into the **Activation delay** field and press Return. Close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/dictation-hotkey.md`](../../feature-catalog/dictation/dictation-hotkey.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-001
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/dictation-hotkey.md`
