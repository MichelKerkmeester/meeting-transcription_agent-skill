---
title: "MUE-112 -- Chat about meetings"
description: "This scenario checks Chat about meetings for MUE-112: a question typed in the composer runs and leaves an answer under it."
version: 1.0.0.0
---

# MUE-112 -- Chat about meetings

---

## 1. OVERVIEW

This scenario checks that a question typed in the Chat composer is sent, that a progress line shows while the answer runs and that an answer appears under the question. It also checks that a second question is added below the first without losing the first answer. A connected meeting AI provider is required, because the answer comes from that provider.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- The fixture recording is in the library and its transcript is ready.
- A meeting AI provider is connected and can answer a question from the Chat screen.

- Feature ID: MUE-112
- Feature Name: Chat about meetings
- Scenario Objective: Two questions about the fixture recording are sent, a progress line shows while each runs and an answer appears under each question.
- Exact Prompt: `I want to ask a question about my recorded meeting and see the answer under it.`

### Exact Command Sequence

1. Click **Chat** in the sidebar.
2. Click **New chat** in the header.
3. Click the composer field and type `What did we decide about the Kestrelite frames?`
4. Click the round arrow button at the right of the composer. Its help text reads **Send question**.
5. Wait for the answer to finish.
6. Move the pointer over the new answer.
7. Click the composer field, type `Who tells the volunteers about the new path?` and send it the same way.

### Expected Signals

- Step 2: the composer is empty and the footer shows the scope and the model.
- Step 3: the text you typed shows in the composer.
- Step 4: the question shows as a message above the composer.
- Step 5: a progress line shows **Finding meeting context** or another short phrase, and the round send button becomes a square stop button while the answer runs.
- Step 6: answer text shows under the question, and a **Copy** action shows on hover.
- Step 7: the second question and its answer appear below the first, and the first answer is still on screen.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when each of the two questions shows as a message and answer text shows under it, and the first answer is still shown after the second send.
- FAIL when a question shows but no answer text ever appears under it, or the first answer disappears from the screen after the second question is sent.

### Failure Triage

1. Look for **Connect your meeting AI provider in AI Settings. Your question is saved here.** above the composer and connect the provider from **Settings** if it shows.
2. Click the model name in the composer footer and check that the chosen provider is not greyed out in the provider menu.
3. Click **New chat**, attach the fixture recording with the @ button and ask the same question again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting AI provider is connected.
- Undo: open **Recent chats**, right-click the newest row, choose **Delete** and click **Delete** in the alert.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-chat/meeting-chat.md`](../../feature-catalog/meeting-chat/meeting-chat.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-112
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/meeting-chat.md`
