---
title: "MUE-228 -- Shortcuts app actions"
description: "This scenario checks Shortcuts app actions for MUE-228: the Shortcuts app lists the six muesli actions and a read action returns the newest dictation"
version: 1.0.0.0
---

# MUE-228 -- Shortcuts app actions

---

## 1. OVERVIEW

This scenario checks that the Shortcuts app lists the six muesli actions and that a shortcut running the read action returns the newest dictation, also with no muesli window open. These actions are how a shortcut or Siri drives dictation and meeting capture, so a missing action removes the whole entry point.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed from a build that carries the app intent metadata, so the Shortcuts app can find its actions. A build made with `MUESLI_USE_XCODE_BUILD=0` carries none, so record `SKIP` there. `scripts/fork.sh build` of this fork carries it.
- Microphone and Accessibility access are granted, so a dictation can paste into another app, and a dictation model is downloaded.
- The Shortcuts app is installed.

- Feature ID: MUE-228
- Feature Name: Shortcuts app actions
- Scenario Objective: The Shortcuts app lists all six muesli actions and **Get Last Dictation** returns the words of the newest dictation.
- Exact Prompt: `I want to run muesli actions from a shortcut and read back my last dictation.`

### Exact Command Sequence

1. Click in a text editor, start a dictation, say `We keep the Kestrelite frames` and stop the dictation.
2. Open the Shortcuts app and create a new shortcut.
3. Search the action list for `muesli`.
4. Add **Get Last Dictation** to the shortcut and run it.
5. Read the result the shortcut shows.
6. Click the muesli icon in the menu bar and choose **Quit**.
7. Run the same shortcut again.

### Expected Signals

- Step 1: the words appear in the text editor.
- Step 3: six actions list under muesli, namely **Start Dictation**, **Stop Dictation**, **Start Meeting Recording**, **Stop Meeting Recording**, **Get Last Dictation** and **Get Last Meeting Notes**.
- Step 4: the shortcut runs to the end and shows a result.
- Step 5: the result holds the same words that appeared in the text editor.
- Step 6: the muesli icon leaves the menu bar.
- Step 7: the same words come back. If the shortcut had to start muesli, its dashboard window may open, which is normal.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when all six actions are listed and the read action returns the words just dictated, also after muesli quit
- FAIL when fewer than six actions are listed, the run reports an error or the result is not the words just dictated

### Failure Triage

1. Open the Dictations page and check that the dictation from step 1 is the newest row.
2. Quit and reopen the Shortcuts app so it reads the installed apps again.
3. Ask Siri `Get my last dictation from muesli` and compare its answer with the text editor.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the installed build carries no app intent metadata and the Shortcuts app lists no muesli action.
- Undo: Delete the shortcut you made and delete the dictation from step 1 on the Dictations page.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/app-intents.md`](../../feature-catalog/app-shell/app-intents.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-228
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/app-intents.md`
