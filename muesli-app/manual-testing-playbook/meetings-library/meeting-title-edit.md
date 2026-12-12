---
title: "MUE-090 -- Rename a meeting"
description: "This scenario checks Rename a meeting for MUE-090: a new name typed into the title of a meeting is saved and still shows after the meeting is closed and reopened."
version: 1.0.0.0
---

# MUE-090 -- Rename a meeting

---

## 1. OVERVIEW

This scenario checks the editable title at the top of a meeting. It renames the fixture recording, goes back to the list and opens the same meeting again. It matters because the title is how a meeting is found later in the library.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- A fixture recording of the fixture script exists in **Meetings** and it is completed. Record the fixture script through the app first if the library has none.

- Feature ID: MUE-090
- Feature Name: Rename a meeting
- Scenario Objective: A new title typed into the header is written to the meeting and survives closing and reopening it.
- Exact Prompt: `I want to give this meeting a clearer name so I can find it again.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar and open the fixture recording.
2. Note the title at the top of the meeting.
3. Click the title, select the old name and type `Lantern Orchard budget`.
4. Press Return.
5. Click **Meetings ›** at the top.
6. Open the same meeting again.

### Expected Signals

- Step 1: the title sits above the start time and the duration of the meeting.
- Step 3: the title becomes an editable field with the cursor in it.
- Step 4: the field shows `Lantern Orchard budget`.
- Step 5: the meeting list shows a row titled `Lantern Orchard budget`.
- Step 6: the reopened meeting shows `Lantern Orchard budget` at the top.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the new name shows in the header, in the meeting list and after the meeting is reopened.
- FAIL when the typed name is lost, or the list or the reopened meeting still shows the old name.

### Failure Triage

1. Click the title and check whether the field holds the old name or the new one.
2. Type the name again, press Return and wait a moment before going back.
3. Quit and reopen muesli, then open the meeting.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no completed fixture recording exists to rename.
- Undo: rename the meeting back to the title you noted in step 2.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/meeting-title-edit.md`](../../feature-catalog/meetings-library/meeting-title-edit.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-090
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/meeting-title-edit.md`
