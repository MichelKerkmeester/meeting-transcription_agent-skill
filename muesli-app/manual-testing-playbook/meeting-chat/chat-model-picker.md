---
title: "MUE-116 -- Chat model choice"
description: "This scenario checks Chat model choice for MUE-116: the model menu changes the model that answers meeting chats and Settings shows the same model."
version: 1.0.0.0
---

# MUE-116 -- Chat model choice

---

## 1. OVERVIEW

This scenario checks that the model name in the Chat composer footer opens the model menu, that a different model can be chosen there and that the same choice then shows in **Settings** under the meeting summaries. The choice is shared with meeting summaries, so the scenario writes down the current model first and puts it back in Undo. No answer is sent, so no network call is needed.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- The provider shown in the composer footer lists at least two models in the model menu that are not greyed out. An on-device model must be downloaded for that.

- Feature ID: MUE-116
- Feature Name: Chat model choice
- Scenario Objective: A model chosen in the composer footer is ticked in the menu, shows in the footer and shows in the same setting in **Settings**.
- Exact Prompt: `I want to choose which model answers my meeting chats and summaries.`

### Exact Command Sequence

1. Click **Chat** in the sidebar and click **New chat** in the header.
2. Write down the model name at the right of the composer footer, then click it.
3. Click the provider menu at the top right of the popover. It carries the accessibility label **Meeting AI provider**.
4. Press Escape to close the menu.
5. Click a model row that has no tick.
6. Press Escape to close the popover.
7. Click the composer field and read the model name in the footer.
8. Click the model name again and click **AI Settings…**.

### Expected Signals

- Step 2: a popover opens with **Model** at the top, a provider menu, a list of models with one ticked, the note **Shared with meeting summaries** and a button **AI Settings…**.
- Step 3: the menu marks the current provider and ends with **Connect a provider…**.
- Step 5: the tick moves to the row you clicked, and a **Thinking level** slider shows when that model offers levels.
- Step 7: the footer shows a different model name from the one you wrote down in step 2.
- Step 8: **Settings** opens with **Meetings** chosen and the **Model** popup under **Meeting Summaries** shows the same label as the row you clicked.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the chosen row carries the tick, the footer shows a new model name and the **Model** popup in **Settings** shows the same label as that row.
- FAIL when the tick does not move, or the footer keeps the earlier model name, or **Settings** shows a different label.

### Failure Triage

1. Open the popover again and check which row carries the tick.
2. Look for an alert titled **Setting could not be changed** and read the message under it.
3. Check that the provider you use is not greyed out in the provider menu.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the selected provider lists only one model.
- Undo: click **Chat** in the sidebar, click **New chat** and choose the model you wrote down in step 2 from the menu in the footer.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-chat/chat-model-picker.md`](../../feature-catalog/meeting-chat/chat-model-picker.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-116
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/chat-model-picker.md`
