---
title: "MUE-171 -- On-device planner"
description: "This scenario checks On-device planner for MUE-171: switching the planner backend to a local Gemma model hides the ChatGPT account row and lets one spoken command run with no sign-in."
version: 1.0.0.0
---

# MUE-171 -- On-device planner

---

## 1. OVERVIEW

This scenario checks that the computer use planner can move from ChatGPT to a Gemma model that is already on disk and that the settings rows around the choice follow it. It then checks that one spoken command is planned and run on this Mac while no ChatGPT account is connected, which is the point of the on-device path. A small local model can still choose a poor step, so the settings rows carry the backend verdict and the trace carries the run.

---

## 2. SCENARIO CONTRACT

Needs: model-download, permission

Preconditions:
- Muesli is installed and open.
- A Gemma 4 model is downloaded on the **Models** page, so an on-device planner is offered.
- A dictation model is downloaded and selected so the spoken command can be transcribed.
- The switch in the **Enable planner** row of the **Computer Use** section is on.
- The switch beside **Computer Use Command** on the **Shortcuts** page is on and a key is shown there.
- **Screen Recording** and **Accessibility** are granted for Muesli in System Settings.
- Muesli is not signed in to ChatGPT.
- **Planner backend** is **ChatGPT** and its **Account** row shows **Sign in with ChatGPT**.
- **Planner model** holds a hosted name.

- Feature ID: MUE-171
- Feature Name: On-device planner
- Scenario Objective: The **On-device** backend hides the **Account** row, leaves only Gemma 4 names in **Planner model**, keeps that state after leaving the pane and lets one spoken command finish on this Mac with no ChatGPT sign-in.
- Exact Prompt: `I want my spoken commands to be planned on this Mac instead of through ChatGPT.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, choose **Experimental** and find the **Computer Use** section.
2. Note the current **Planner backend** value and the model name in **Planner model**.
3. Open the **Planner backend** menu and choose **On-device**.
4. Read the rows between **Planner backend** and **Planner model**, then open the **Planner model** menu and read the names in it.
5. Click **General** in the settings list, click **Experimental** again and read the same two rows.
6. Open TextEdit, press Command and N for a new document and click in its text area.
7. Hold the **Computer Use Command** key, say `type the word lantern` and release it.
8. Wait for the indicator to stop, open **Dictations**, right-click the entry that holds your spoken words and choose **Copy CUA Trace**.
9. Click back in the TextEdit document and press Command and V.

### Expected Signals

- Step 3: the menu lists **ChatGPT** and **On-device**.
- Step 4: no **Account** row sits under **Planner backend** and the **Planner model** menu lists Gemma 4 names only.
- Step 5: **Planner backend** still reads **On-device** and the note under **Planner model** reads **Planning runs on this Mac. No ChatGPT sign-in is needed.**
- Step 7: the indicator shows the spoken words, and from the first action on a step status such as **Typing** takes their place.
- Step 8: the indicator stops on **Done** and the word `lantern` appears in the TextEdit document.
- Step 9: the pasted trace holds **CUA Command**, a **Final Status** line that reads done and a **Step Trail** with one **Planning** line per step.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when **Planner backend** stays on **On-device** after the pane is left and reopened, no **Account** row shows, **Planner model** offers Gemma 4 names only and one spoken command ends on **Done** with `lantern` in the document and a trace whose **Final Status** reads done.
- FAIL when the backend menu shows **ChatGPT** again, an **Account** row stays, a hosted name stays in **Planner model**, the run asks to connect ChatGPT or the command ends without **Done** and without the word in the document.

### Failure Triage

1. Open **Models** and check that a Gemma 4 model is on disk, then reopen **Experimental** and see whether **Planner backend** offers **On-device** a second time.
2. Set **Planner backend** back to **ChatGPT** and repeat the spoken command. A sign-in request there means the earlier run used the hosted planner.
3. Set **Planner backend** to **On-device**, repeat the command in a fresh TextEdit document and read the **Step Trail** to see which step the local model chose.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no Gemma 4 model is downloaded.
- Undo: set **Planner backend** back to **ChatGPT** and check that **Account** shows **Sign in with ChatGPT** again. Close the TextEdit document without saving. On **Dictations**, use **Delete dictation** on the entry the command added and confirm with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`computer-use/computer-use-local-planner.md`](../../feature-catalog/computer-use/computer-use-local-planner.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Computer use
- Playbook ID: MUE-171
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `computer-use/computer-use-local-planner.md`
