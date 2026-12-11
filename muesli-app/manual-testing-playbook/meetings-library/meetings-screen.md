---
title: "MUE-079 -- Meetings screen"
description: "This scenario checks Meetings screen for MUE-079: a row in the meeting list opens the meeting page from the keyboard and Escape returns to the list."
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
- Scenario Objective: The fixture row opens its meeting page from the keyboard and Escape brings the list back, while the scope menu and the switch change what the page shows.
- Exact Prompt: `I want to open a meeting from my list and then come back to the list.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Read the top of the page and the bar along the bottom edge.
3. Press the down arrow until the row of `Lantern Orchard check-in` is highlighted, then press Return.
4. Press Escape.
5. Click the scope menu right of the search field and choose **People**.
6. Click **Meetings** in the switch at the top of the People view.
7. Read the small header above the newest group of rows.
8. Type `lantern` into the field whose placeholder reads **Search meetings…**.
9. Clear that field and type `zzz`.
10. Click **Clear filters**.

### Expected Signals

- Step 1: the page has no title. The search field sits at the top with **All meetings** on its right, the **Today** band sits under it, and the list holds a one-line row for `Lantern Orchard check-in` with its start time and its length.
- Step 2: the bottom bar reads **Meetings** and the meeting count on the left, and **Open meeting** with a Return key cap, **Ask** with Command-J and **Actions** with Command-K on the right.
- Step 3: the highlight moves one row per press and Return replaces the list with the meeting page, with the title large at the top and a back button reading **Back to Meetings**.
- Step 4: the meeting list is back on screen with the same row highlighted.
- Step 5: the rows give way to a search field that reads **Search people…**.
- Step 6: the meeting rows and the bottom bar are back.
- Step 7: the rows sit under an uppercased header that reads **Today**, **Yesterday** or a weekday with its day and month, and each older day has a header of its own.
- Step 8: the list keeps the fixture row and drops every other meeting; the **Today** band steps aside.
- Step 9: the empty state appears with a **Clear filters** button and a second line that asks for another title, source, time range or folder.
- Step 10: the field is empty and the full list is back under its day headers.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when Return opens the meeting page, Escape returns to the list and the scope menu and the switch change what the page shows.
- FAIL when Return leaves the list unchanged, Escape does not bring the list back or the People view cannot be reached and left.

### Failure Triage

1. Click the search field first, since the arrow keys move the highlight only while no other text field holds the keyboard.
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
