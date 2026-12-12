---
title: "MUE-014 -- App context for dictation"
description: "This scenario checks App context for dictation for MUE-014: with the setting on, a dictation records the nearby app and the text before the cursor."
version: 1.0.0.0
---

# MUE-014 -- App context for dictation

---

## 1. OVERVIEW

This scenario checks that turning on App context lets a dictation read the app you are dictating into and the text before the cursor. The captured text is added to the cleanup prompt and stored with the dictation. No screen shows the prompt itself, so the run reads the stored value back from the command line.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- Microphone and Accessibility are granted to muesli in System Settings.
- Screen Recording is not granted to muesli and muesli was restarted after that state was set.
- The **AI transcript cleanup** switch is on in the **Dictations** pane of **Settings**.
- A local dictation model is downloaded from **Models**.
- The **Privacy** switch on the **Timeline** page is off.
- The **App context** switch is off.

- Feature ID: MUE-014
- Feature Name: App context for dictation
- Scenario Objective: With App context on, a dictation into TextEdit stores TextEdit and the line typed before the cursor as its app context.
- Exact Prompt: `I want muesli to use the text already on screen in the app I am dictating into.`

### Exact Command Sequence

1. Open **Settings** in the sidebar and choose the **Dictations** pane.
2. Scroll to the **Advanced** section and check that the **App context** switch is off.
3. Turn the **App context** switch on.
4. Read the **Screen OCR context** row.
5. Open TextEdit, type `The Lantern Orchard budget is ready.` and leave the caret at the end of the line.
6. Start a dictation with your dictation shortcut, say `Velmoor lanterns` and stop it.
7. In Terminal run `muesli-cli dictations list --limit 1`.

### Expected Signals

- Step 2: the switch is off and the **Screen OCR context** row is greyed out with the text **Turn on App context first.**
- Step 3: the **App context** switch shows on.
- Step 4: the row shows a **Grant** button and the text **Grant Screen Recording to add frontmost-window OCR text.**
- Step 6: the spoken words appear at the end of the line in TextEdit.
- Step 7: exit status 0 and `data` holds one row whose `appContext` starts with `TextEdit|` and holds a `doc:` part with the start of the line you typed.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the newest dictation holds the typed line in its app context and the **Screen OCR context** row stops asking for App context.
- FAIL when the newest dictation holds no document text, the **App context** switch does not stay on or the **Screen OCR context** row still reads **Turn on App context first.**

### Failure Triage

1. Click once inside the TextEdit document before you start the dictation so the caret sits in the text.
2. Check that Accessibility is still granted to muesli in System Settings.
3. Check that **AI transcript cleanup** is still on, then repeat the dictation.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Accessibility permission is granted.
- Undo: turn the **App context** switch off in **Settings**, select the test dictation in **Dictations**, press Control-X and confirm **Delete** and close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/app-context.md`](../../feature-catalog/dictation/app-context.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-014
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/app-context.md`
