---
title: "MUE-019 -- Microphone selection"
description: "This scenario checks Microphone selection for MUE-019: a chosen input device stays selected after a restart and dictation records from it."
version: 1.0.0.0
---

# MUE-019 -- Microphone selection

---

## 1. OVERVIEW

This scenario checks that the **Microphone** menu in the **Transcription** section lists the input devices of this Mac and keeps the chosen one after a restart. The dictation at the end shows that recording still works with the chosen device.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- The **Microphone** row in the **Dictations** pane of **Settings** is set to **Automatic**.
- A local dictation model is downloaded from **Models**.
- Microphone, Accessibility and Input Monitoring are granted to muesli in System Settings.
- TextEdit is open with an empty document.

- Feature ID: MUE-019
- Feature Name: Microphone selection
- Scenario Objective: A chosen input device shows on the **Microphone** row, survives a restart and records a dictation.
- Exact Prompt: `I want dictation to listen through a particular microphone on this Mac.`

### Exact Command Sequence

1. Open **Settings** in the sidebar and choose the **Dictations** pane.
2. Find the **Transcription** section and open the **Microphone** menu.
3. Choose one input device from the menu.
4. Quit muesli, open it again and return to the **Microphone** row in **Settings**.
5. Open TextEdit, click in the document, start a dictation with your dictation shortcut, say the fixture line about the Kestrelite frames and stop it.
6. Open **Dictations** in the sidebar.

### Expected Signals

- Step 2: the menu holds **Automatic** and the input devices this Mac reports.
- Step 3: the row shows the name of the device you chose.
- Step 4: the row still shows the same device name after the restart.
- Step 5: the words you said appear in TextEdit.
- Step 6: a new row sits under **TODAY** with those words.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the chosen device stays on the row after a restart and a dictation made with it reaches TextEdit and the history.
- FAIL when the row falls back to **Automatic** after the restart, the menu lists no input device or the dictation with the chosen device produces no text.

### Failure Triage

1. Reopen **Settings** and read the row again after a few seconds, because the device list loads in the background.
2. Check that the device is still connected and still listed in the sound settings of macOS.
3. Set the row back to **Automatic** and repeat the dictation to see whether the microphone works at all.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Microphone permission is not granted to muesli.
- Undo: set **Microphone** back to **Automatic** and select the test dictation in **Dictations**, press Control-X and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/microphone-selection.md`](../../feature-catalog/dictation/microphone-selection.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-019
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/microphone-selection.md`
