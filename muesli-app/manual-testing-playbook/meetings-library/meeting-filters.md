---
title: "MUE-081 -- Meeting list filters"
description: "This scenario checks Meeting list filters for MUE-081: the order menu reverses the meeting list and the date menu narrows it to a shorter range."
version: 1.0.0.0
---

# MUE-081 -- Meeting list filters

---

## 1. OVERVIEW

This scenario checks **Sort order** and **Date range** in the action panel and the way each chosen value changes the meeting list. It then checks the **Search meetings…** field and the **Clear filters** action. The record sources in the scope menu appear only after an iPhone has synced with this Mac, so this run does not depend on them.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- The library holds at least two meetings, including the fixture recording with the title `Lantern Orchard check-in`. Record the fixture script through the app if that recording is not there yet and set that title on the meeting.
- At least one meeting in the library started more than a day ago, so **Date range** offers a range besides **All time**.

- Feature ID: MUE-081
- Feature Name: Meeting list filters
- Scenario Objective: **Oldest first** reverses the row order and **Last 2 days** then shows as the chosen range while the rows older than two days leave the list.
- Exact Prompt: `I want to sort my meeting list the other way round and then narrow it to a shorter time range.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Read the row at the top of the list.
3. Press Command-K and choose **Oldest first** in **Sort order**.
4. Press Command-K and choose **Newest first** in **Sort order**.
5. Press Command-K and open **Date range**, then read the ranges it lists.
6. Choose **Last 2 days**.
7. Press Command-K, open **Date range** and choose **All time**.
8. Type `lantern` into the field whose placeholder reads **Search meetings…**.
9. Clear that field.
10. Choose **Last 2 days** in **Date range** and type `zzz` into the search field.
11. Press Command-K and choose **Clear filters**, or use the **Clear filters** button in the empty state.

### Expected Signals

- Step 2: the list starts with the most recent meeting.
- Step 3: the row that was last is now first, and **Sort order** in the action panel ticks **Oldest first** when you open it again.
- Step 4: the order returns to how it started.
- Step 5: **Date range** lists **All time** with a checkmark beside it and at least **Last 2 days** below it.
- Step 6: **Date range** shows **Last 2 days** with a checkmark and the list drops every meeting that started more than two days ago.
- Step 7: **All time** is checked again and the full list is back.
- Step 8: the list narrows to the fixture row while the date range stays as it was.
- Step 9: the full list of that range returns.
- Step 10: the empty state appears with a **Clear filters** button.
- Step 11: the date range is **All time**, the search field is empty and every meeting is back.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when **Oldest first** reverses the order and **Last 2 days** shows as the chosen range while the rows older than two days leave the list. **All time** then clears the range and brings every row back.
- FAIL when the order never changes, the chosen range never shows as checked or a meeting older than two days stays listed.

### Failure Triage

1. Check the library holds a second meeting with a different start time, since one row cannot show an order change.
2. Open **Date range** again and read which ranges it lists, since a library with only today's meetings offers nothing besides **All time**.
3. Clear the search field and set the scope menu back to **All meetings**, since a search or a folder narrows the rows before the sort order applies.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting in the library started more than a day ago.
- Undo: Nothing to undo, because step 7 puts **Date range** back on **All time** and step 4 puts **Sort order** back on **Newest first**.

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
