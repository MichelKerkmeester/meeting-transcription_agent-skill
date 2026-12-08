---
title: "MUE-118 -- Chat library and document tools"
description: "This scenario checks Chat library and document tools for MUE-118: a chat with no meeting attached searches saved history with the search tool and lists that step under the answer."
version: 1.0.0.0
---

# MUE-118 -- Chat library and document tools

---

## 1. OVERVIEW

This scenario checks that a chat with no meeting attached can still search saved history through its own tools. Each tool call is listed under the answer with its state and its output. The tools that read an attached document need a document attached to the chat and are not part of this run.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- A meeting AI provider answers: open **Settings**, choose **Meetings** and check that **Summary backend** names a provider that is signed in or keyed.
- The fixture recording of the fixture script is in the library.

- Feature ID: MUE-118
- Feature Name: Chat library and document tools
- Scenario Objective: A general chat reaches the fixture recording through a history search step and answers from it.
- Exact Prompt: `I want to ask my chat about a meeting without attaching that meeting first.`

### Exact Command Sequence

1. Click **Chat** in the sidebar.
2. Click **New chat** and check that the scope button in the composer reads **Saved history**.
3. Type `What did we agree about the lanterns?` into the composer and press Return.
4. Wait until the answer is complete.
5. Click the line that starts with **Research** above the answer text.
6. Click the row titled **Search history**.
7. Read the **Input** and **Output** sections of that row, then read the answer.

### Expected Signals

- Step 2: the scope button reads **Saved history** and no meeting chip sits above the composer.
- Step 3: the question shows as your message and a working line shows the assistant is busy.
- Step 4: an answer appears. It names the lanterns and repeats a fact from the recording such as the Kestrelite frames or the move to the south path.
- Step 5: the line opens into a list of tool steps, each with a state.
- Step 6: the row shows the state **Completed** and opens into its **Input** and **Output** sections.
- Step 7: **Input** holds the search terms and **Output** gives a count of what the search returned.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a completed **Search history** step appears under the answer and the answer repeats a fact from the fixture recording
- FAIL when no tool step appears under the answer, or the answer says your history holds nothing about the lanterns, or the search step never reaches **Completed**

### Failure Triage

1. Ask a shorter question such as `lanterns` and check whether a search step appears.
2. Check the **Summary backend** row under **Meetings** in **Settings**, then press **Try again** under the answer.
3. Check that no meeting is attached to the chat, because an attached meeting turns the request into meeting retrieval instead.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting AI provider is connected.
- Undo: Click the clock button in the header, right-click the row in **Conversations** and choose **Delete**, then confirm.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-chat/chat-tools.md`](../../feature-catalog/meeting-chat/chat-tools.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-118
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/chat-tools.md`
