---
title: "MUE-121 -- Chat sessions"
description: "This scenario checks Chat sessions for MUE-121: a chat is listed in Conversations, renamed, reopened with its question and answer and then deleted."
version: 1.0.0.0
---

# MUE-121 -- Chat sessions

---

## 1. OVERVIEW

Each saved conversation is a session with a title, a scope and its turns. This scenario checks that the chat is kept in the list, that the list can rename it, that it reopens with its question and answer and that it can be deleted.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- A meeting AI provider answers: open **Settings**, choose **Meetings** and check that **Summary backend** names a provider that is signed in or keyed.
- The fixture recording of the fixture script is in the library.
- No chat is named `Lantern check-in`.

- Feature ID: MUE-121
- Feature Name: Chat sessions
- Scenario Objective: A chat is listed, renamed to `Lantern check-in`, reopened with its question and answer and removed from the list.
- Exact Prompt: `I want to find an old chat again, give it a better name and remove one I no longer need.`

### Exact Command Sequence

1. Click **Chat** in the sidebar.
2. Click **New chat**.
3. Click the scope button, choose **Specific meetings** in the **Meeting context** sheet, tick the fixture recording and click **Apply**.
4. Type `What did we decide about the north path?` into the composer and press Return.
5. Wait until the answer is complete, then click the clock button in the header. Its tooltip reads **Recent chats**.
6. Right-click the top row in **Conversations**, choose **Rename**, type `Lantern check-in` into the **Chat title** field and click **Save**.
7. Click **New chat**, then click `Lantern check-in` under **Recent chats**.
8. Click the clock button, right-click the `Lantern check-in` row, choose **Delete** and confirm with **Delete**.

### Expected Signals

- Step 4: the question shows as your message and a working line shows the assistant is busy.
- Step 5: the answer appears under the question, and the popover lists your conversations with a title and a date.
- Step 6: the alert reads **Rename chat**. After **Save** the row shows `Lantern check-in`.
- Step 7: **New chat** clears the composer and the index shows **Recent chats** with `Lantern check-in`. Selecting it shows the question and the answer again.
- Step 8: the alert reads **Delete this chat?**. After **Delete** the row is gone from the list.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the chat is listed, renamed to `Lantern check-in`, reopened with its question and answer and then removed after **Delete**
- FAIL when the chat never appears in **Conversations**, or the new name is not kept, or reopening shows no question, or the row stays after **Delete**

### Failure Triage

1. Open the **Conversations** popover again and check whether the old title comes back, which means the rename was not saved.
2. Check that the row you renamed is the one you created, since the list puts the most recent chat at the top.
3. Wait while the **Loading conversation…** line is shown, then open the chat again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting AI provider is connected.
- Undo: Nothing to undo. The chat was deleted in the last step. Delete the fixture recording when the run is over.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-chat/chat-sessions.md`](../../feature-catalog/meeting-chat/chat-sessions.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-121
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/chat-sessions.md`
