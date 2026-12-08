---
title: "MUE-143 -- Timeline"
description: "This scenario checks Timeline for MUE-143: one feed groups the fixture meeting and the fixture dictation by day, and its search, activity picker and date menu narrow it."
version: 1.0.0.0
---

# MUE-143 -- Timeline

---

## 1. OVERVIEW

This scenario checks that the timeline shows the fixture recording and a dictation in one day-grouped feed, and that the search field, the activity picker and the date menu each narrow that feed. It also checks that a stat card above the feed opens the matching Insights section. The timeline is how a person finds an earlier recording without knowing which page holds it.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- The fixture recording exists: record the fixture script through the app, or use an earlier fixture recording that is still in the library.
- The fixture meeting shows **Completed** in **Meetings**.
- A dictation exists that holds the word `lantern`.
- The date menu is on **All time**, which shows no label beside its icon, and the activity picker is on **All activity**.

- Feature ID: MUE-143
- Feature Name: Timeline
- Scenario Objective: The feed shows both fixture records by day and each of the three controls narrows it.
- Exact Prompt: `I want to see everything I recorded in one list and narrow it down to one word or one day.`

### Exact Command Sequence

1. Open Muesli and click **Timeline** in the sidebar.
2. Read the day header above the fixture meeting row.
3. Type `Kestrelite` into the field whose placeholder reads **Search activity…**.
4. Open the picker that shows **All activity** and choose **Meetings**.
5. Clear the search field.
6. Open the date menu at the right end of the filter bar and choose **Last 2 days**.
7. Click the **day streak** card.

### Expected Signals

- Step 1: the page header reads **Timeline** and the four cards above the feed read **day streak**, **words dictated**, **avg WPM** and **meetings**. The rows sit under upper-case day headers.
- Step 2: the header is **TODAY** or **YESTERDAY** or a date. The meeting row beneath it shows the fixture meeting title with a duration and **Completed**.
- Step 3: the list narrows to the rows whose text holds `Kestrelite` and the dictation row drops out.
- Step 4: only meeting rows remain and the picker shows **Meetings**.
- Step 6: the list holds entries from the last two days only and the filter bar now shows the words **Last 2 days**.
- Step 7: the Insights screen opens with **INSIGHTS** in its header.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the feed groups the fixture records by day and each of the three controls narrows it. The fixture meeting stays listed while it falls inside the chosen range.
- FAIL when the search word does not narrow the feed, the **Meetings** choice leaves a dictation row, the date menu leaves an entry older than two days or the stat card opens nothing.

### Failure Triage

1. Clear the search field and set the activity picker back to **All activity**, then check that the fixture meeting row is in the feed at all.
2. Check the meeting shows **Completed** in **Meetings**, because a meeting still processing has no transcript to match.
3. Open the date menu and choose **All time**, because a filter left from an earlier run hides newer rows.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture meeting is not in the library.
- Undo: clear the search field, set the activity picker back to **All activity** and set the date menu back to **All time**, then click **Back to Timeline**.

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
