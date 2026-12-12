---
title: "MUE-169 -- Questions during a run"
description: "This scenario checks Questions during a run for MUE-169: a spoken settings request with a missing choice shows a question in the floating indicator and Cancel or an option answer closes it."
version: 1.0.0.0
---

# MUE-169 -- Questions during a run

---

## 1. OVERVIEW

When a spoken Muesli settings request lacks a choice, the settings planner asks for it and the run waits for the answer. This scenario checks the question in the floating indicator: its heading, its option buttons, the field for a typed answer, the disabled Submit button, Cancel and an answer that lets the run continue. Whether the planner asks at all depends on your wording, so a request it settles on its own shows no question and the evidence says so.

---

## 2. SCENARIO CONTRACT

Needs: network-backend, permission

Preconditions:
- muesli is installed and open.
- Microphone, Accessibility, Input Monitoring and Screen Recording are granted to muesli.
- Dictation works on this Mac, so the spoken command can be transcribed.
- On **Shortcuts**, the **Computer Use Command** switch is on and its badge shows **Right ⌘**.
- On **Settings**, then **Experimental**, **Computer Use** shows **Enable planner** on, **Planner backend** set to **ChatGPT** and **Signed in** on its **Account** row.
- The floating indicator is the classic one, so the question opens beside it.

- Feature ID: MUE-169
- Feature Name: Questions during a run
- Scenario Objective: The question appears for an ambiguous shortcut request, Submit stays disabled while the answer field is empty, Cancel ends the run and an option answer ends it as well.
- Exact Prompt: `I want muesli to ask me which side of the Command key to use before it changes my computer use shortcut.`

### Exact Command Sequence

1. Click **Shortcuts** in the sidebar and note the key on the **Computer Use Command** badge.
2. Hold that key, say `Set the computer use shortcut to Command` and release.
3. Look at the panel that replaces the floating indicator and check that the answer field is empty.
4. Look at the **Submit** button.
5. Click **Cancel**.
6. Hold the key again, say the same command and release, then click the option that names the side your badge shows.
7. Look at the badge after the panel closes.

### Expected Signals

- Step 2: the floating indicator shows **Parsing command**, then the panel replaces it.
- Step 3: the panel shows **Your answer**, a question, one button per option and a field marked **Or type your answer**.
- Step 4: **Submit** is greyed out while the field is empty.
- Step 5: the panel closes and the floating indicator shows **Cancelled**.
- Step 6: the panel closes as soon as you click an option and the run ends on **Done**.
- Step 7: the badge shows the same key as in step 1.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the panel shows **Your answer**, the option buttons, **Or type your answer**, **Cancel** and a greyed **Submit** and when **Cancel** ends the run on **Cancelled** and an option answer ends it on **Done** with the badge unchanged
- FAIL when no panel appears for an ambiguous request or **Submit** works while the field is empty or the panel stays open after **Cancel** or after an option is clicked

### Failure Triage

1. If no panel appears, repeat the command and say only the word Command for the key.
2. If the panel closes as soon as it opens, check that the **Account** row in **Computer Use** shows **Signed in** and repeat.
3. If the badge keeps its key after the option answer, the chosen side matched the old one, which is the expected result.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the settings planner settles the side on its own and no question appears.
- Undo: If the badge changed, click **Change…** in the **Computer Use Command** section and press the side noted in step 1 while the row reads **Press a modifier key...**. Then on **Dictations** select each of the two rows the spoken commands added, press Control-X and confirm with **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`computer-use/computer-use-questions.md`](../../feature-catalog/computer-use/computer-use-questions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Computer use
- Playbook ID: MUE-169
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `computer-use/computer-use-questions.md`
