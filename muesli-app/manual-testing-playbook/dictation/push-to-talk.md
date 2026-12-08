---
title: "MUE-002 -- Hold to talk"
description: "This scenario checks Hold to talk for MUE-002: holding the dictation key records while it is down and the released take lands at the cursor, while a quick tap lands nothing."
version: 1.0.0.0
---

# MUE-002 -- Hold to talk

---

## 1. OVERVIEW

This scenario checks the hold gesture of the dictation shortcut in another app. The take must record only while the key is held and the released take must be transcribed. A quick tap must leave the document alone.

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
- The **Recording mode** menu shows **Hold to talk** and the shortcut badge shows `Right ⌥`.

- Feature ID: MUE-002
- Feature Name: Hold to talk
- Scenario Objective: A held key records the spoken sentence and inserts it at the cursor on release. A quick tap inserts nothing.
- Exact Prompt: `I want to hold a key while I speak and see the sentence appear where my cursor is.`

### Exact Command Sequence

1. Open **Shortcuts** in the sidebar.
2. In the **Dictation** section, read the caption and the shortcut badge.
3. Open TextEdit, make a new document and click in it.
4. Hold the right Option key down and say "The Kestrelite frames cost three hundred." Keep the key down until the sentence ends.
5. Release the right Option key.
6. Wait for the text to appear in the document.
7. Tap the right Option key once and let go immediately.
8. Wait two seconds.

### Expected Signals

- Step 2: the caption reads **Hold to record, release to transcribe** and the badge shows `Right ⌥`.
- Step 4: the floating recording indicator appears with a moving waveform and stays while the key is held.
- Step 5: the waveform stops and the indicator shows **Transcribing**.
- Step 6: the spoken sentence appears at the cursor in the document.
- Step 8: the document holds no new text and the indicator is gone.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the sentence lands only after the key is released and the quick tap adds no text.
- FAIL when a held take inserts nothing, text lands before the release or the quick tap inserts a transcript.

### Failure Triage

1. Check that the key was held for longer than a second: a release before the activation delay ends a take without a transcript.
2. Click in the document again before speaking: the take goes to the frontmost app at the moment it stops.
3. Open **Dictations** and check whether the take was saved there.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Microphone permission is not granted.
- Undo: on **Dictations**, hover the new row, click the trash button whose help reads **Delete dictation** and confirm **Delete**. Close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/push-to-talk.md`](../../feature-catalog/dictation/push-to-talk.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-002
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/push-to-talk.md`
