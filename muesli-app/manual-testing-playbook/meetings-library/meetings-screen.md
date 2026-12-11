---
title: "MUE-079 -- Meetings screen"
description: "This scenario checks Meetings screen for MUE-079: a row in the meeting list opens the meeting page and the back button returns to the list."
version: 1.0.0.0
---

# MUE-079 -- Meetings screen

---

## 1. OVERVIEW

This scenario checks the Meetings page of a library that already holds the fixture recording and the way one row opens the meeting page. Every other meeting view is reached from this list, so a row that does not open leaves the rest of the library out of reach.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- The fixture recording is in the library with the title `Lantern Orchard check-in`. Record the fixture script through the app if no such recording is there yet and set that title on the meeting.

- Feature ID: MUE-079
- Feature Name: Meetings screen
- Scenario Objective: Selecting the fixture row opens its meeting page and the back button brings the list back while each segment shows its own content.
- Exact Prompt: `I want to open a meeting from my list and then come back to the list.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Move the pointer over the round button at the bottom right of the page and read the label that appears.
3. Click the row of `Lantern Orchard check-in`.
4. Click **Back to Meetings**.
5. Click **People** in the control under the page title.
6. Click **Meetings** in the same control.
7. Read the small header above the newest group of rows.
8. Type `lantern` into the field whose placeholder reads **Filter by title**.
9. Clear that field and type `zzz`.
10. Click **Clear filters**.

### Expected Signals

- Step 1: the page header reads **Meetings** and the list holds a row for `Lantern Orchard check-in` with its start time, its length and a preview of its text.
- Step 2: a label reading **Quick Note** appears beside the round button.
- Step 3: the list is replaced by the meeting page, with the title large at the top and a back button reading **Back to Meetings**.
- Step 4: the meeting list is back on screen.
- Step 5: the rows give way to a search field that reads **Search people…**.
- Step 6: the meeting rows are back.
- Step 7: the rows sit under an uppercased header that reads **Today**, **Yesterday** or a weekday with its day and month, and each older day has a header of its own.
- Step 8: the list keeps the fixture row and drops every other meeting.
- Step 9: the empty state appears with a **Clear filters** button and a second line that asks for another title, source, time range or folder.
- Step 10: the field is empty and the full list is back under its day headers.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the row opens the meeting page, the back button returns to the list and each segment changes what the page shows.
- FAIL when clicking the row leaves the list unchanged, the back button is missing or a segment does not change the page.

### Failure Triage

1. Click the title text of the row rather than the empty space at its right edge, since the folder and delete buttons own that part of the row.
2. Quit and reopen Muesli, then open the row again, since a fresh window rebuilds the list.
3. Check the sidebar shows **Meetings** highlighted, since another page can hold a stale meeting page.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording is missing from the library.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/meetings-screen.md`](../../feature-catalog/meetings-library/meetings-screen.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-079
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/meetings-screen.md`
