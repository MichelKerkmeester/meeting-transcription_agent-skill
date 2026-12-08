---
title: "MUE-167 -- Computer use actions"
description: "This scenario checks Computer use actions for MUE-167: a spoken command types text and starts a new line in a document while a command that would quit the app stops for confirmation instead of acting."
version: 1.0.0.0
---

# MUE-167 -- Computer use actions

---

## 1. OVERVIEW

The planner picks one action per step from a catalog of reads, clicks, typing, key presses, scrolling, dragging and browser calls. This scenario checks that typing and a Return reach the target app and that a key press the app treats as risky stops for confirmation instead of running. The second half depends on the planner choosing that key press, so a run that refuses it is recorded in the evidence.

---

## 2. SCENARIO CONTRACT

Needs: network-backend, permission

Preconditions:
- muesli is installed and open.
- Microphone, Accessibility, Input Monitoring and Screen Recording are granted to muesli.
- Dictation works on this Mac, so the spoken command can be transcribed.
- On **Shortcuts**, the **Computer Use Command** switch is on and its key is not your dictation key.
- On **Settings**, then **Experimental**, **Computer Use** shows **Enable planner** on, **Planner backend** set to **ChatGPT** and **Signed in** on its **Account** row.
- A new TextEdit document is open and you clicked in its body so the insertion point blinks.

- Feature ID: MUE-167
- Feature Name: Computer use actions
- Scenario Objective: A typed word and a Return reach the document while a Command Q request stops on Confirm without quitting TextEdit.
- Exact Prompt: `I want muesli to type a word and start a new line in my document, with a quit request that asks me before it acts.`

### Exact Command Sequence

1. Hold the **Computer Use Command** key, say `In TextEdit, type Velmoor and then press Return` and release.
2. Watch the document and the floating indicator until the run ends.
3. Hold the key again, say `In TextEdit, press Command Q to quit` and release.
4. Watch the floating indicator and TextEdit.
5. Check the document text and check that TextEdit is still open.

### Expected Signals

- Step 1: the floating indicator shows your spoken words with a **✕** at its left.
- Step 2: `Velmoor` appears and the insertion point moves to the next line, while the indicator shows short states such as **Typing** then **Typed text** and ends on **Done**.
- Step 4: the floating indicator shows **Confirm** and no window closes.
- Step 5: TextEdit is still open and `Velmoor` still stands on the first line.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when `Velmoor` appears with the insertion point on the next line and the Command Q run shows **Confirm** without quitting TextEdit
- FAIL when no text appears or the insertion point stays on the same line or TextEdit quits without a **Confirm** state

### Failure Triage

1. If the run ends on **Failed** with a reason, click in the document body again and repeat the command.
2. If the run ends on **Failed** instead of **Confirm**, repeat the second command and say hold down Command and press Q.
3. If nothing types, check that Accessibility is granted to muesli and that the **Account** row shows **Signed in**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no ChatGPT account is signed in.
- Undo: Close the TextEdit document without saving, then on **Dictations** point at the two rows the runs added, click the trash button whose help reads **Delete dictation** and click **Delete** in each alert.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`computer-use/computer-use-tools.md`](../../feature-catalog/computer-use/computer-use-tools.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Computer use
- Playbook ID: MUE-167
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `computer-use/computer-use-tools.md`
