---
title: "MUE-170 -- Computer use settings"
description: "This scenario checks Computer use settings for MUE-170: the Computer Use section shows the planner, backend, model, thinking and timeout controls, a timeout change survives a pane switch and the planner switch stops spoken commands when it is off."
version: 1.0.0.0
---

# MUE-170 -- Computer use settings

---

## 1. OVERVIEW

The Computer Use settings choose the planner, its backend and model, the thinking effort and the execution timeout. This scenario checks the rows in the section, a timeout change that survives leaving the pane and a spoken command that ends on Failed while the planner is switched off. It puts both changed values back at the end.

---

## 2. SCENARIO CONTRACT

Needs: network-backend, permission

Preconditions:
- muesli is installed and open.
- Microphone, Accessibility, Input Monitoring and Screen Recording are granted to muesli.
- Dictation works on this Mac, so the spoken command can be transcribed.
- On **Shortcuts**, the **Computer Use Command** switch is on and its key is not your dictation key.
- The **Computer Use** section shows **Signed in** on its **Account** row.
- You know the current value of **Execution timeout**, so you can put it back.

- Feature ID: MUE-170
- Feature Name: Computer use settings
- Scenario Objective: The section shows its rows, the timeout keeps a new value after leaving the pane and a command ends on Failed while Enable planner is off.
- Exact Prompt: `I want to look at the computer use settings, shorten the timeout and see what happens when I switch the planner off.`

### Exact Command Sequence

1. Click **Settings** in the sidebar and choose **Experimental**.
2. Read **Enable planner**, **Planner backend**, **Planner model**, **Thinking** and **Execution timeout** in **Computer Use**.
3. Click **Planner backend** and read the menu.
4. Press Escape.
5. Type `30` into the **Execution timeout** field and press Return.
6. Click **General**.
7. Click **Experimental** and read **Execution timeout** again.
8. Switch **Enable planner** off.
9. Hold the **Computer Use Command** key, say `Open TextEdit` and release.
10. Watch the floating indicator and the screen.

### Expected Signals

- Step 2: those rows appear, with **Enable planner** on, **Planner backend** showing **ChatGPT**, **Planner model** showing **GPT-6.1 Sol (default)** unless you changed it, **Thinking** showing **Medium** unless you changed it and **Execution timeout** showing its number with **seconds** at its right.
- Step 3: the menu lists **ChatGPT** and **On-device**.
- Step 5: the field shows 30 with **seconds** at its right.
- Step 7: the field still shows 30 after you leave the pane and come back.
- Step 9: the floating indicator shows **Parsing command** and then **Failed**.
- Step 10: TextEdit does not come to the front and no window opens.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the rows named in step 2 appear with their values, the timeout keeps 30 after leaving the pane and the spoken command ends on **Failed** with TextEdit staying closed
- FAIL when a row is missing or the timeout goes back on its own or a spoken command still runs while **Enable planner** is off

### Failure Triage

1. If **Thinking** is missing, the selected **Planner model** offers no efforts, so note it and carry on.
2. If the field goes back on its own, click **General** and return to **Experimental** once more before reporting.
3. If a command ends on **Failed** while **Enable planner** is on, check that the **Account** row shows **Signed in**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the ChatGPT account is signed out.
- Undo: Set **Execution timeout** back to the value you noted, then switch **Enable planner** back on. On **Dictations** use **Delete dictation** on the row the spoken command added and confirm with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`computer-use/computer-use-settings.md`](../../feature-catalog/computer-use/computer-use-settings.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Computer use
- Playbook ID: MUE-170
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `computer-use/computer-use-settings.md`
