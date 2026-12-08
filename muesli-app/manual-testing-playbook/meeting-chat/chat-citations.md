---
title: "MUE-114 -- Chat citations"
description: "This scenario checks Chat citations for MUE-114: every numbered marker in an answer opens the passage it used and the meeting behind it."
version: 1.0.0.0
---

# MUE-114 -- Chat citations

---

## 1. OVERVIEW

This scenario checks that an answer about the fixture recording keeps numbered source markers, that a marker and a row in the source list both open the cited passage, and that the meeting opens at that passage with a way back to the chat. It also checks that the source list counts the meetings and the passages and groups the rows by meeting. The app shows these sources only when the provider returns a marker for the passages it used.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- The fixture recording is in the library and its transcript is ready.
- A meeting AI provider is connected and can answer a question from the Chat screen.

- Feature ID: MUE-114
- Feature Name: Chat citations
- Scenario Objective: A marker in the answer and a row in the source list both open the cited excerpt, and **Open in meeting** shows that passage in the meeting.
- Exact Prompt: `I want to see where an answer comes from and open that part of the meeting.`

### Exact Command Sequence

1. Click **Chat** in the sidebar and click **New chat** in the header.
2. Click the scope button in the composer footer, choose **Specific meetings**, tick the fixture recording and click **Apply**.
3. Click the composer field and type `What did Doctor Bramble say about the budget?`
4. Click the round arrow button whose help text reads **Send question**.
5. When the answer shows, click a numbered marker inside the answer text.
6. Press Escape to close the popover, then click the source list title under the answer to open it.
7. Click the first row in that list and click **Open in meeting**.
8. Click **Back to Chat** at the top left of the meeting.

### Expected Signals

- Step 1: the composer is empty and the footer shows the scope and the model.
- Step 3: a chip with the title of the fixture recording shows above the field and the text you type shows in the field.
- Step 4: the question shows above and an answer is written under it.
- Step 5: a popover shows the kind of the passage, the meeting title, the date and the excerpt, with a button **Open in meeting**.
- Step 6: the list under the answer is titled with a count of meetings and passages, the rows sit under the meeting title and each row keeps the number of its marker.
- Step 7: the meeting opens with a banner that names the kind of the passage and repeats the excerpt.
- Step 8: the Chat screen returns with the same question and answer, and the source list is still under the answer.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a marker and a list row both open the cited excerpt, and **Open in meeting** opens the meeting at that passage with a way back to the chat.
- FAIL when a marker opens nothing, or the popover shows no excerpt, or **Open in meeting** stays disabled for a meeting that is still in the library.

### Failure Triage

1. Read the answer and check that it carries at least one numbered marker. An answer with no marker means the provider sent no references, so ask again.
2. Open the source list and check that each row carries the same number as a marker in the answer.
3. Open the meeting from the **Meetings** screen and check that it is still in the library before you retry the marker.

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
| [`meeting-chat/chat-citations.md`](../../feature-catalog/meeting-chat/chat-citations.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-114
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/chat-citations.md`
