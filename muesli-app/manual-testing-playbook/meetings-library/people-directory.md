---
title: "MUE-091 -- People directory"
description: "This scenario checks People directory for MUE-091: the People side of the meetings picker searches the people of the library and opens the meetings a person attended."
version: 1.0.0.0
---

# MUE-091 -- People directory

---

## 1. OVERVIEW

This scenario checks the people view of the **Meetings** page. It searches for the fixture people, opens one person and then opens a meeting from that person. It matters because a person is often the fastest way back to an old meeting.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- A fixture recording of the fixture script exists in **Meetings** and it is completed. Record the fixture script through the app first if the library has none.
- The fixture recording lists `Captain Teasel` and `Doctor Bramble` as people. Add both with **Edit people…** (Shift-Command-P) on the meeting page if they are missing.

- Feature ID: MUE-091
- Feature Name: People directory
- Scenario Objective: A search narrows the people list and a meeting opens from the person who attended it.
- Exact Prompt: `I want to find the meetings I had with one of the people in my library.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Click **People** in the picker under the page title.
3. Type `Kestrelite` into **Search people…**.
4. Clear the search field and type `Teasel`.
5. Click the `Captain Teasel` row.
6. Click the meeting row under the name.
7. Click **Meetings ›** at the top, click **People** and read the left of the `Captain Teasel` row.

### Expected Signals

- Step 2: the page shows a search field and a list that includes `Captain Teasel` and `Doctor Bramble`.
- Step 3: the list shows **No people found.**
- Step 4: the list shows only `Captain Teasel`.
- Step 5: the page shows `Captain Teasel` as a heading and the meetings that person attended.
- Step 6: the meeting opens with **Meetings ›** at the top.
- Step 7: a small round badge with the initials `CT` sits before the name and the email address.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the search narrows the list to the matching person and a meeting opens from that person.
- FAIL when a search leaves people who do not match, or choosing a person opens no meetings, or a meeting row opens nothing.

### Failure Triage

1. Open the fixture recording and check its **People** popover for the two names.
2. Clear the search field and check that the full list appears again.
3. Quit and reopen muesli, then open **People** again.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording lists no people.
- Undo: click **Meetings ›** at the top of the open meeting, then click **Meetings** in the picker and clear the search field. The directory itself changes nothing.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/people-directory.md`](../../feature-catalog/meetings-library/people-directory.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-091
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/people-directory.md`
