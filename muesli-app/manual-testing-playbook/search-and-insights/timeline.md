---
title: "MUE-143 -- Timeline"
description: "This scenario checks Timeline for MUE-143: one keyboard list groups the fixture meeting and the fixture dictation by day, and its search, activity menu and date menu narrow it."
version: 1.0.0.0
---

# MUE-143 -- Timeline

---

## 1. OVERVIEW

This scenario checks that the timeline shows the fixture recording and a dictation in one day-grouped list of one-line rows, and that the search field, the activity menu and the date menu each narrow it. It also checks that Return opens the meeting and that a figure in the gray line under the search field opens the matching Insights section. The timeline is how a person finds an earlier recording without knowing which page holds it.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- The fixture recording exists: record the fixture script through the app, or use an earlier fixture recording that is still in the library.
- The fixture meeting shows **Completed** in **Meetings**.
- A dictation exists that holds the word `lantern`.
- The date menu is on **All time**, which shows no label beside its icon, and the activity menu beside the search field is on **All activity**.

- Feature ID: MUE-143
- Feature Name: Timeline
- Scenario Objective: The list shows both fixture records by day, each of the three controls narrows it and Return opens the meeting.
- Exact Prompt: `I want to see everything I recorded in one list and narrow it down to one word or one day.`

### Exact Command Sequence

1. Open Muesli and click **Timeline** in the sidebar.
2. Read the day header above the fixture meeting row.
3. Type `Kestrelite` into the field whose placeholder reads **Search activity…**.
4. Open the menu that shows **All activity** and choose **Meetings**.
5. Clear the search field, press the down arrow until the fixture meeting row is highlighted and press Return, then click the crumb above the meeting title.
6. Open the date menu at the right end of the gray line under the search field and choose **Last 2 days**.
7. Click the figure that ends in **day streak**.

### Expected Signals

- Step 1: no page title; the search field tops the page and the gray line under it reads a **day streak**, **words**, **WPM** and **meetings** figure. The rows are one line each under upper-case day headers, and the bottom bar names the highlighted row's action with a Return key cap.
- Step 2: the header is **TODAY** or **YESTERDAY** or a date. The meeting row beneath it shows its start time on the left, the fixture meeting title, its length and a gray **Meeting** tag.
- Step 3: the list narrows to the rows whose text holds `Kestrelite` and the dictation row drops out.
- Step 4: only meeting rows remain and the menu shows **Meetings**.
- Step 5: the bottom bar reads **Open meeting**, Return opens the fixture meeting page and the crumb returns to the timeline.
- Step 6: the list holds entries from the last two days only and the date menu now shows the words **Last 2 days**.
- Step 7: the Insights screen opens with **INSIGHTS** in its header.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the list groups the fixture records by day, each of the three controls narrows it and Return opens the meeting. The fixture meeting stays listed while it falls inside the chosen range.
- FAIL when the search word does not narrow the list, the **Meetings** choice leaves a dictation row, the date menu leaves an entry older than two days, Return opens nothing or the figure opens nothing.

### Failure Triage

1. Clear the search field and set the activity menu back to **All activity**, then check that the fixture meeting row is in the list at all.
2. Check the meeting shows **Completed** in **Meetings**, because a meeting still processing has no transcript to match.
3. Open the date menu and choose **All time**, because a filter left from an earlier run hides newer rows.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture meeting is not in the library.
- Undo: clear the search field, set the activity menu back to **All activity** and set the date menu back to **All time**, then click **Back to Timeline**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`search-and-insights/timeline.md`](../../feature-catalog/search-and-insights/timeline.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Search and insights
- Playbook ID: MUE-143
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `search-and-insights/timeline.md`
