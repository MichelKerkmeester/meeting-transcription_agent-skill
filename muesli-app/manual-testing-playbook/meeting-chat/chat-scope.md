---
title: "MUE-113 -- Chat scope"
description: "This scenario checks Chat scope for MUE-113: the scope picker narrows a conversation to chosen meetings and dates and the footer reports it."
version: 1.0.0.0
---

# MUE-113 -- Chat scope

---

## 1. OVERVIEW

This scenario checks that the scope picker narrows a conversation to specific meetings and to a date range, and that the composer footer reports the scope it applied. It also checks that Cancel leaves the earlier scope in place. The scope is what decides which saved meetings a question can search.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- The fixture recording is in the library and its transcript is ready.

- Feature ID: MUE-113
- Feature Name: Chat scope
- Scenario Objective: Cancel leaves the earlier scope unchanged and Apply then narrows the composer to the ticked meeting and the chosen dates.
- Exact Prompt: `I want to limit a chat to one meeting and a date range.`

### Exact Command Sequence

1. Click **Chat** in the sidebar.
2. Click **New chat** in the header.
3. Click the composer field and then the scope button in the composer footer. It reads **Saved history**.
4. Click **Specific meetings** and tick the fixture recording.
5. Click **Cancel**.
6. Click the composer field and then the scope button again.
7. Click **Specific meetings**, tick the fixture recording and turn on **Date range**.
8. Click **Apply** and then click the composer field.

### Expected Signals

- Step 3: a sheet titled **Meeting context** opens with **All saved meetings**, **Folder** and **Specific meetings** across the top, and the row above the list reads **No meetings selected**.
- Step 4: the row reads **1 selected** and **Clear selection** appears.
- Step 5: the sheet closes.
- Step 6: the sheet opens again and the row reads **No meetings selected** again, because Cancel kept the earlier scope.
- Step 7: **From** and **Through** date pickers show and the tick stays on the fixture recording.
- Step 8: the sheet closes, a chip with the meeting title shows above the field and the footer shows the dates.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when Cancel leaves the earlier scope in place and Apply narrows the composer to the ticked meeting and the chosen dates.
- FAIL when the sheet reopens with a ticked meeting after Cancel, or the composer shows no meeting chip after Apply, or the dates are missing from the footer.

### Failure Triage

1. Click the composer field and then the scope button again, and compare the tick and the dates with what you applied.
2. Choose **Folder** without picking a folder and check that **Apply** is greyed out.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no saved meeting is in the library.
- Undo: open **Recent chats**, right-click the row named **New chat**, choose **Delete** and click **Delete** in the alert.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meeting-chat/chat-scope.md`](../../feature-catalog/meeting-chat/chat-scope.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meeting chat
- Playbook ID: MUE-113
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meeting-chat/chat-scope.md`
