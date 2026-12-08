---
title: "MUE-151 -- Daily recaps"
description: "This scenario checks Daily recaps for MUE-151: generating a daily recap, its source list and the copied summary"
version: 1.0.0.0
---

# MUE-151 -- Daily recaps

---

## 1. OVERVIEW

This scenario checks a generated daily recap, the sources it uses and the copy action. A recap is written from the screen history of one day plus any other source the user turns on. The first recap of a Mac waits twelve hours after the first capture, so the button stays disabled until then.

---

## 2. SCENARIO CONTRACT

Needs: network-backend

Preconditions:
- Muesli is installed and open.
- Time Turner is on. In Settings the **Screen history** row shows its switch on.
- The first capture was made more than twelve hours ago.
- Today holds captures that show readable text with the fixture words `Velmoor` and `Lantern Orchard`.
- In **Recap settings** the **Backend** row reads **ChatGPT** and the ChatGPT account is signed in.
- No recap exists for today.

- Feature ID: MUE-151
- Feature Name: Daily recaps
- Scenario Objective: A generated recap shows its three sections with source buttons and the copy action puts the prose on the clipboard.
- Exact Prompt: `I want a summary of my day from my screen history and I want to copy it into a note.`

### Exact Command Sequence

1. Open Muesli and click **Time Turner** in the sidebar.
2. Click the **Recap** tab.
3. Click the button at the top right, whose help text reads **Choose sources**.
4. Click outside the popover to close it.
5. Click **Generate**.
6. Click the copy button, whose help text reads **Copy summary text without screenshot references or model details**.
7. Open TextEdit and make a new document.
8. Paste with `Command V`.

### Expected Signals

- Step 1: a page titled **Time Turner** opens.
- Step 2: the **Daily recap** heading shows the backend and model under it and the **Generate** button sits at the right.
- Step 3: a popover titled **Skill sources** opens with a **Time Turner** row that reads **Always included** and a switch for each other source such as **Meetings**.
- Step 4: the popover closes.
- Step 5: a spinner with **Reading selected sources…** shows, then the recap lists **Work covered**, **Decisions** and **Possible follow-ups**, each with its source buttons.
- Step 6: the copy icon turns into a check mark for about two seconds.
- Step 7: TextEdit opens with an empty document.
- Step 8: the pasted text holds the section names and the recap prose, with no screenshot times and no model name.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the recap appears under a heading for each section that has findings, with its source buttons, and the pasted text holds the prose without screenshot references or model details
- FAIL when **Generate** does nothing, generation ends with an error instead of a recap, a section that has findings lacks its heading or the pasted text carries screenshot times or model details

### Failure Triage

1. Read the note above the **Generate** button. It names the reason when generation is not available.
2. Click the gear whose help text reads **Model and automatic recap schedule** and check the **Backend** row.
3. Check that the **History** tab for today holds captures with readable text, since a day without readable text ends with **No readable content from the selected sources for this day.**

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the first capture was made less than twelve hours ago, so **Generate** stays disabled with a date in the note.
- Undo: Nothing to undo. The recap stays saved for today and no setting was changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/time-turner-recaps.md`](../../feature-catalog/screen-memory/time-turner-recaps.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-151
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/time-turner-recaps.md`
