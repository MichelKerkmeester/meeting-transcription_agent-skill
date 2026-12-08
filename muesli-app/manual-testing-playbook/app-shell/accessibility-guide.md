---
title: "MUE-215 -- Permission drag guide"
description: "This scenario checks Permission drag guide for MUE-215: a floating panel sits over System Settings with a draggable row for muesli and reports the drop while the access is still missing."
version: 1.0.0.0
---

# MUE-215 -- Permission drag guide

---

## 1. OVERVIEW

This scenario checks the guide that appears when setup sends a user to System Settings for **Accessibility**: a small dark panel with a drag instruction and a row that carries the app icon and name, then the message shown after a drop inside the list. Adding muesli by hand is the only way to grant this permission, so a guide that does not appear or does not keep the row draggable leaves the user stuck. The drop itself is only an attempt, so the panel must keep guiding after it.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Setup has not been finished on this Mac, so the setup window still opens in place of the dashboard.
- Microphone access is already granted to this muesli copy, so the permission step opens on **Accessibility**.
- Accessibility access is not granted to this muesli copy, because the guide only appears while it is missing.
- At least one transcription model is already on disk, and the model on the first card of the model step is that one, so the step offers **Continue**.
- The System Settings window is at its normal size, because the guide places itself only over a large enough window.

- Feature ID: MUE-215
- Feature Name: Permission drag guide
- Scenario Objective: The guide appears over System Settings with a draggable app row, and after a drop inside the permission list it shows the turn-on message with **If it appears above, turn on its switch**.
- Exact Prompt: `I want to add muesli to the accessibility list by dragging the row the app shows me.`

### Exact Command Sequence

1. Start Muesli and type `Captain Teasel` into **Enter your name**.
2. Click the **Dictation** card and then click **Continue**.
3. On **Choose your transcription model** click the button that reads **Continue**, then click **Continue** on the **Dictation Shortcut** step.
4. On the **Accessibility** step click **Grant Permission**.
5. In the macOS dialog click the button that opens System Settings. If no dialog appeared, click the app button that now reads **Open Settings**.
6. Look at the System Settings window.
7. Drag the row that carries the muesli icon from the floating panel into the list of apps in System Settings and let go inside that list.
8. Look at the panel straight after the drop.

### Expected Signals

- Step 2: the window shows **Choose your transcription model**.
- Step 3: the window shows **Dictation Shortcut** and, after its **Continue**, the permission step with the title **Accessibility** and the line **Paste transcribed text into other apps**.
- Step 4: the app button changes to **Waiting for macOS...** and a few seconds later to **Open Settings** while the permission is still missing, and macOS may show its own dialog about the permission.
- Step 5: System Settings opens in front and the setup window hides behind it.
- Step 6: a dark rounded panel with an arrow shows **Drag this row up into this list** or **Drag this row down into this list**, and a wide row under that text carries the muesli icon and name.
- Step 7: the row follows the pointer while the panel stays where it is.
- Step 8: the panel shrinks to a bar whose title asks you to turn the app on, with the line **If it appears above, turn on its switch** below it, and the draggable row is gone at that moment.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the guide appears over System Settings with the drag instruction and the app row, and straight after a drop inside the list it shows the turn-on bar with **If it appears above, turn on its switch**.
- FAIL when no panel appears while Accessibility is still off, the row cannot be dragged, or the panel keeps the drag instruction straight after a drop inside the list.

### Failure Triage

1. Look at the panel within a few seconds of the drop, because the row comes back with the drag instruction while the access is still missing.
2. Check that the System Settings window is still its normal size, because the guide places itself only over a large enough window.
3. Check that Accessibility is still off for muesli, because the guide closes as soon as the access exists.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example accessibility access is already granted to this copy, so the guide never appears.
- Undo: quit System Settings and click **Set up later** in the setup window. If the drop added muesli to the accessibility list, turn its switch off there.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/accessibility-guide.md`](../../feature-catalog/app-shell/accessibility-guide.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-215
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/accessibility-guide.md`
