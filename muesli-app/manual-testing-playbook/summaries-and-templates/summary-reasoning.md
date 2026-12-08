---
title: "MUE-100 -- Summary thinking level"
description: "This scenario checks Summary thinking level for MUE-100: the chosen thinking level shows in Settings and again in the chat model menu."
version: 1.0.0.0
---

# MUE-100 -- Summary thinking level

---

## 1. OVERVIEW

The thinking row sets how much effort the ChatGPT and OpenAI summary models spend on a meeting summary. This scenario checks that the row shows for the ChatGPT backend, that a new level appears at once and that the same level shows in the meeting chat model menu. The effort a request carries is not visible in the app.

---

## 2. SCENARIO CONTRACT

Needs: network-backend

Preconditions:
- Muesli is installed and open.
- A ChatGPT account is signed in and the **Summary backend** row reads **ChatGPT**.
- The **Model** row in **Meeting Summaries** reads **GPT-6.1 Sol (default)**.
- The level at the right of the **Thinking** row is noted before step 3.

- Feature ID: MUE-100
- Feature Name: Summary thinking level
- Scenario Objective: A level moved on the **Thinking** row shows at once, appears with the same name in the meeting chat model menu and is still there after returning from Chat.
- Exact Prompt: `I want to raise how much the summary model thinks about my meeting notes and see the same level in chat.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, then click **Meetings** in the row of settings sections.
2. Find the **Thinking** row in **Meeting Summaries** and note the level word at its right.
3. Drag the **Thinking** slider to its right end.
4. Click **Chat** in the sidebar and click the model button in the message box. Its tooltip reads **Choose the model and thinking level shared by meeting chats and summaries**.
5. Look at the slider in the popover, just above **Shared with meeting summaries**.
6. Click **AI Settings…** in that popover.
7. Look at the **Thinking** row on the pane that opens.

### Expected Signals

- Step 2: the **Thinking** row shows a slider with one level word at its right.
- Step 3: the level word at the right of the row changes to **Maximum** as the slider reaches its end.
- Step 5: the slider in the popover shows **Maximum** at its right.
- Step 6: Settings opens on the **Meetings** pane.
- Step 7: the **Thinking** row still shows **Maximum**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the level word moves to **Maximum**, the chat popover shows the same level and the level is still there after returning to Settings
- FAIL when the **Thinking** row is missing while **ChatGPT** is the backend, the level word does not follow the slider, the chat popover shows another level, or the level is gone after returning

### Failure Triage

1. Check that the **Summary backend** row reads **ChatGPT** and that the **Model** row names a model with a level list.
2. Click the slider and move it with the arrow keys instead of dragging.
3. Quit muesli, open it again and look at the **Thinking** row once more.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no ChatGPT account is signed in.
- Undo: set the **Thinking** slider back to the level noted in step 2.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/summary-reasoning.md`](../../feature-catalog/summaries-and-templates/summary-reasoning.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-100
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/summary-reasoning.md`
