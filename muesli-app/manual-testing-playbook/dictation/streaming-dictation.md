---
title: "MUE-005 -- Live streaming dictation"
description: "This scenario checks Live streaming dictation for MUE-005: with the Nemotron 3.5 Multilingual model the words appear at the cursor while the user speaks, not after the stop."
version: 1.0.0.0
---

# MUE-005 -- Live streaming dictation

---

## 1. OVERVIEW

This scenario checks the streaming dictation path. A hands-free take with the local streaming model must type each new word at the cursor while the microphone is still recording. The finished sentence must stay in place once the take stops.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- macOS 15 or later is installed.
- Muesli is installed and open.
- Muesli was set up so that dictation goes to the frontmost app and not to a voice note.
- The fixture script from the root playbook is at hand to read aloud.
- The **Nemotron 3.5 Multilingual** model is downloaded from **Models**.
- In **Dictations**, **Provider** is **Local** and **Dictation model** is **Nemotron 3.5 Multilingual**.
- Microphone, Accessibility and Input Monitoring are granted to muesli.
- The switch in the **Dictation** section of **Shortcuts** is on, the switch in the **Hands-Free Mode** section is on and the shortcut badge shows `Right ⌥`.

- Feature ID: MUE-005
- Feature Name: Live streaming dictation
- Scenario Objective: A hands-free take with the streaming model types words at the cursor while the user speaks. The sentence stays once after the stop.
- Exact Prompt: `I want to see the words appear while I speak instead of waiting until I stop.`

### Exact Command Sequence

1. Open **Settings** in the sidebar and choose **Dictations**.
2. In the **Speech Recognition** section, read the **Provider** row and the **Dictation model** row.
3. Open TextEdit, make a new document and click in it.
4. Tap the right Option key twice in quick succession and let go after each tap.
5. Say "Good morning. This is the Lantern Orchard planning check-in" at a normal pace and watch the document while you speak.
6. Tap the right Option key once.
7. Read the document again after the tap.

### Expected Signals

- Step 2: the rows show **Local** and **Nemotron 3.5 Multilingual**.
- Step 4: the recording indicator appears with a moving waveform.
- Step 5: words appear at the cursor within a few seconds of speaking and before you stop. Each update only adds to the end of the text.
- Step 6: the indicator leaves the recording state.
- Step 7: the sentence stays in the document and is not typed a second time.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when words appear at the cursor while you are still speaking and the finished text stays once.
- FAIL when nothing appears until the take stops, the live words never appear or the text is inserted twice.

### Failure Triage

1. Read the **Dictation model** row again: a fallback model in place of **Nemotron 3.5 Multilingual** explains the missing live text.
2. Say a longer sentence: the first chunk needs a second or two of audio before it can decode.
3. Watch the recording indicator during the double tap to see whether a hands-free take started at all.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the streaming model is not downloaded.
- Undo: nothing to undo in settings. On **Dictations**, hover the new row, click the trash button whose help reads **Delete dictation** and confirm **Delete**. Close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/streaming-dictation.md`](../../feature-catalog/dictation/streaming-dictation.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-005
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/streaming-dictation.md`
