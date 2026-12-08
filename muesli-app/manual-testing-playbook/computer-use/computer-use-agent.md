---
title: "MUE-166 -- Computer use agent"
description: "This scenario checks Computer use agent for MUE-166: holding the Computer Use Command key records a spoken command, the floating indicator shows the words and a stop control while the run reports its final state on screen and on Dictations."
version: 1.0.0.0
---

# MUE-166 -- Computer use agent

---

## 1. OVERVIEW

A spoken command makes muesli act in another app, one tool action at a time, while the floating indicator shows the words you said and a control that stops the run. This scenario checks that the loop runs, that the words and the stop control stay visible and that the end of the run is reported. It uses TextEdit and the fixture words only.

---

## 2. SCENARIO CONTRACT

Needs: network-backend, permission

Preconditions:
- muesli is installed and open.
- Microphone, Accessibility, Input Monitoring and Screen Recording are granted to muesli.
- Dictation works on this Mac, so the spoken command can be transcribed.
- On **Shortcuts**, the **Computer Use Command** switch is on and its key is not your dictation key.
- On **Settings**, then **Experimental**, the **Computer Use** section shows **Enable planner** on, **Planner backend** set to **ChatGPT** and **Signed in** on its **Account** row.
- A new TextEdit document is open with an empty body and you clicked in it so the insertion point blinks.

- Feature ID: MUE-166
- Feature Name: Computer use agent
- Scenario Objective: A spoken two-line typing command reaches TextEdit and ends on Done while a second run ends as soon as the stop control is clicked.
- Exact Prompt: `I want to tell muesli to type two words into a new document, watch each action and stop the next command part way.`

### Exact Command Sequence

1. Hold the **Computer Use Command** key, say `In TextEdit, type Velmoor on the first line and lantern on the second line` and release.
2. Watch the floating indicator and TextEdit until the run ends.
3. Click **Dictations** in the sidebar and find the row with your spoken words.
4. Hold the key again, say `In TextEdit, type the word Kestrelite` and release.
5. Click the **✕** that appears at the left of the floating indicator.
6. Watch the floating indicator and TextEdit.

### Expected Signals

- Step 1: the floating indicator shows **Parsing command**, then your spoken words and a **✕** at its left.
- Step 2: the document shows `Velmoor` on the first line and `lantern` on the second, while the indicator swaps to short states such as **Reading screen** or **Typing** and ends on **Done**.
- Step 3: the row with your spoken words carries **Done**.
- Step 4: the spoken words appear again with the **✕** at their left.
- Step 5: the floating indicator stops showing the command as soon as you click the **✕**.
- Step 6: no `Kestrelite` appears in the document.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the floating indicator shows the spoken words and ends on **Done**, both fixture words land in TextEdit, the Dictations row carries **Done** and the second run ends when you click the **✕**
- FAIL when the floating indicator never shows the spoken words or **Done** or the second run keeps acting after you click the **✕**

### Failure Triage

1. If the run ends on **Failed**, check that the **Account** row in **Computer Use** shows **Signed in**, then repeat the command.
2. If the words never appear, click in the document body again, grant Accessibility to muesli in System Settings and repeat.
3. If holding the key does nothing, check that the **Computer Use Command** switch is on and that its key differs from your dictation key.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no ChatGPT account is signed in.
- Undo: On **Dictations**, point at the two rows the runs added, click the trash button whose help reads **Delete dictation** and click **Delete** in each alert. Close the TextEdit document without saving.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`computer-use/computer-use-agent.md`](../../feature-catalog/computer-use/computer-use-agent.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Computer use
- Playbook ID: MUE-166
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `computer-use/computer-use-agent.md`
