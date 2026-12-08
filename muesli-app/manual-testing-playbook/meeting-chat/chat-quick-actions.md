---
title: "MUE-117 -- Chat quick actions"
description: "This scenario checks Chat quick actions for MUE-117: the plus menu in the Chat composer writes a prepared question into the composer and sends nothing."
version: 1.0.0.0
---

# MUE-117 -- Chat quick actions

---

## 1. OVERVIEW

This scenario checks the prepared questions that the Chat composer offers from its plus menu. Choosing one writes a full question into the composer so it can be read and edited before sending. The app never sends the question by itself.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- The Chat screen is idle, with no answer being written.

- Feature ID: MUE-117
- Feature Name: Chat quick actions
- Scenario Objective: A prepared question chosen from the plus menu appears in the composer and stays unsent.
- Exact Prompt: `I want to drop a prepared question into the chat box and read it before I send anything.`

### Exact Command Sequence

1. Click **Chat** in the sidebar.
2. Click **New chat** in the header.
3. Click the plus button in the composer footer. Its tooltip reads **Prepare a question**.
4. Read the four entries in the menu.
5. Choose **Decisions**.
6. Look at the composer and at the conversation area.

### Expected Signals

- Step 3: a menu opens under the plus button.
- Step 4: the menu lists **My next steps**, **Decisions**, **Draft follow-up** and **Weekly recap**.
- Step 5: the menu closes and the composer holds a full question about the decisions that were agreed, with a request to cite each decision.
- Step 6: the caret sits in the composer and the conversation area is still empty. No answer line and no working line appear.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the composer holds the prepared decisions question, the caret sits in it and no message is sent
- FAIL when one of the four menu entries is missing, or the composer stays empty after a choice, or an answer starts without a send

### Failure Triage

1. Click **New chat** and choose **Decisions** again, to see whether the composer fills on a second try.
2. Choose **Draft follow-up** and check whether the composer fills from that entry as well.
3. Check that the Chat screen is idle: no spinner in the composer and no answer in progress.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Chat screen is busy with another answer.
- Undo: Click **New chat** to clear the prepared text. Nothing was saved and no setting changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-chat/chat-quick-actions.md`](../../feature-catalog/meeting-chat/chat-quick-actions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-117
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/chat-quick-actions.md`
