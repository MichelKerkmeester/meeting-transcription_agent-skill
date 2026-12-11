---
title: "MUE-081 -- Meeting list filters"
description: "This scenario checks Meeting list filters for MUE-081: the order menu reverses the meeting list and the date menu narrows it to a shorter range."
version: 1.0.0.0
---

# MUE-081 -- Meeting list filters

---

## 1. OVERVIEW

This scenario checks the order menu and the date range menu above the meeting list and the way each chosen value shows on its own button. The third control in that row is the device source picker, which appears only after an iPhone has synced with this Mac, so this run does not depend on it.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- The library holds at least two meetings, including the fixture recording with the title `Lantern Orchard check-in`. Record the fixture script through the app if that recording is not there yet and set that title on the meeting.
- At least one meeting in the library started more than a day ago, so the date menu offers a range besides **All time**.

- Feature ID: MUE-081
- Feature Name: Meeting list filters
- Scenario Objective: **Oldest first** reverses the row order and **Last 2 days** then shows on the filter button while the rows older than two days leave the list.
- Exact Prompt: `I want to sort my meeting list the other way round and then narrow it to a shorter time range.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Read the row at the top of the list and the button above it.
3. Click the button that reads **Newest first** and choose **Oldest first**.
4. Click the button that now reads **Oldest first** and choose **Newest first**.
5. Click the filter button whose help text reads **Filter meetings by date** and read the ranges it lists.
6. Choose **Last 2 days**.
7. Open the same menu and choose **All time**.
8. Type `lantern` into the field whose placeholder reads **Filter by title**.
9. Clear that field.
10. Choose **Last 2 days** from the date menu and type `zzz` into the title field.
11. Click **Clear filters**.

### Expected Signals

- Step 2: the sort button reads **Newest first** and the list starts with the most recent meeting.
- Step 3: the sort button reads **Oldest first** and the row that was last is now first.
- Step 4: the button reads **Newest first** and the order returns to how it started.
- Step 5: the menu lists **All time** with a checkmark beside it and at least **Last 2 days** below it.
- Step 6: the filter button shows **Last 2 days** beside its icon. The list drops every meeting that started more than two days ago.
- Step 7: the range name leaves the button and the full list is back.
- Step 8: the list narrows to the fixture row while the date button keeps its range.
- Step 9: the full list of that range returns.
- Step 10: the empty state appears with a **Clear filters** button.
- Step 11: the date button reads **All time**, the title field is empty and every meeting is back.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when **Oldest first** reverses the order and **Last 2 days** shows on the filter button while the rows older than two days leave the list. **All time** then clears the name and brings every row back.
- FAIL when the order never changes, the chosen range name never appears on the button or a meeting older than two days stays listed.

### Failure Triage

1. Check the library holds a second meeting with a different start time, since one row cannot show an order change.
2. Open the date menu again and read which ranges it lists, since a library with only today's meetings offers nothing besides **All time**.
3. Widen the window, since the order and filter buttons move onto their own line in a narrow one.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting in the library started more than a day ago.
- Undo: Nothing to undo, because step 7 puts the date menu back on **All time** and step 4 puts the order back on **Newest first**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/meeting-filters.md`](../../feature-catalog/meetings-library/meeting-filters.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-081
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/meeting-filters.md`
