---
title: "MUE-004 -- Double-tap dictation"
description: "This scenario checks Double-tap dictation for MUE-004: two quick taps of the dictation key start a hands-free take that the next single tap stops."
version: 1.0.0.0
---

# MUE-004 -- Double-tap dictation

---

## 1. OVERVIEW

This scenario checks the double tap gesture. Two quick taps must start a take that keeps recording with no key held. The next single tap must insert the sentence once. The switch in **Hands-Free Mode** must remove the gesture again.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- Muesli was set up so that dictation goes to the frontmost app and not to a voice note.
- The fixture script from the root playbook is at hand to read aloud.
- A local dictation model is downloaded and selected in **Dictations**.
- Microphone, Accessibility and Input Monitoring are granted to muesli.
- The switch in the **Hands-Free Mode** section of **Shortcuts** is on.
- The switch in the **Dictation** section of **Shortcuts** is on and the shortcut badge shows `Right ⌥`.

- Feature ID: MUE-004
- Feature Name: Double-tap dictation
- Scenario Objective: A double tap records hands-free, the next tap stops and inserts the sentence once and a double tap inserts nothing while the switch is off.
- Exact Prompt: `I want to tap my dictation key twice and keep talking without holding anything.`

### Exact Command Sequence

1. Open **Shortcuts** in the sidebar.
2. Find the **Hands-Free Mode** section and read its switch.
3. Open TextEdit, make a new document and click in it.
4. Tap the right Option key twice in quick succession and let go after each tap.
5. Say "Then we keep the Kestrelite frames and drop the painted glass" with no key held.
6. Tap the right Option key once and let go.
7. Wait for the text to appear in the document.
8. Return to **Shortcuts** and turn the switch in **Hands-Free Mode** off.
9. Return to TextEdit, click at the end of the text and tap the right Option key twice in quick succession.
10. Wait three seconds.

### Expected Signals

- Step 2: the switch is on.
- Step 4: the recording indicator appears and keeps a moving waveform with no key held.
- Step 6: the indicator leaves the recording state and the take is transcribed.
- Step 7: the spoken sentence appears in the document once.
- Step 8: the switch is off.
- Step 10: the document gains no text and the indicator is gone.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the double tap records hands-free, the next tap inserts the sentence once and a double tap inserts nothing with the switch off.
- FAIL when a double tap records only while a key is held, the next tap does not stop the take, the sentence appears twice or a double tap still records with the switch off.

### Failure Triage

1. Tap faster. The second press must land within about a third of a second of the first, otherwise each tap becomes a separate short take.
2. Check that the badge still shows `Right ⌥` and that the switch in the **Dictation** section is on.
3. Open **Dictations** and count the new rows to see how many takes were recorded.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Microphone permission is not granted.
- Undo: turn the switch in **Hands-Free Mode** back on. On **Dictations**, hover each new row, click the trash button whose help reads **Delete dictation** and confirm **Delete**. Close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/double-tap-dictation.md`](../../feature-catalog/dictation/double-tap-dictation.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-004
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/double-tap-dictation.md`
