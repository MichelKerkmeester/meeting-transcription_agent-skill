---
title: "MUE-144 -- Insights"
description: "This scenario checks Insights for MUE-144: the all-time totals, the four ranges, the daily activity heatmap and the word clouds all load from local history."
version: 1.0.0.0
---

# MUE-144 -- Insights

---

## 1. OVERVIEW

This scenario checks that the Insights screen opens from a figure of the Timeline header and shows the all-time totals, a range that can be changed, a heatmap that switches between dictated words and meetings and one word cloud for dictations and one for meetings. It matters because these panels are the only place that sums a person's local history in one view.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- The fixture recording exists in the library and its meeting shows **Completed**.
- A dictation exists that holds the word `lantern`.

- Feature ID: MUE-144
- Feature Name: Insights
- Scenario Objective: Every panel renders from local history and the range picker and the activity metric each change what they control.
- Exact Prompt: `I want to see my totals and my daily activity and then look at the last thirty days instead.`

### Exact Command Sequence

1. Open Muesli and click **Timeline** in the sidebar.
2. Click the **words** figure in the gray line under the search field.
3. Read the header and the four range choices.
4. Read the numbers in the top panel under **Words dictated · all time** and **Words transcribed in meetings · all time**.
5. Click **30 days**.
6. In **DAILY ACTIVITY** click **Meetings** and point at a filled cell.
7. Scroll to **STREAKS** and then to **MOST-USED WORDS**.
8. Click **Back to Timeline**.

### Expected Signals

- Step 2: the Insights screen replaces the timeline and the header reads **INSIGHTS** with **Private and on-device** beneath it.
- Step 3: the range picker offers **30 days**, **90 days**, **12 months** and **All time** with **90 days** selected.
- Step 4: the large number is the all-time dictated words and the line under it reads **Words dictated · all time**, with a meeting word count beneath.
- Step 5: the picker marks **30 days** and the **OVERVIEW** panel reads **Active days** with a number of 30 or less.
- Step 6: the subtitle under **DAILY ACTIVITY** changes to **Meetings recorded each day** and a cell shows a count and a date.
- Step 7: **STREAKS** shows **Current streak**, **Longest streak** and **Active in this period**. **MOST-USED WORDS** shows a **DICTATIONS** cloud and a **MEETINGS** cloud.
- Step 8: the timeline is back with the same figures in its gray line.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when every panel fills from local history and both the range picker and the **Meetings** metric change the figures they control.
- FAIL when a panel stays empty or on its loading state, the range picker leaves **90 days** selected or **Meetings** leaves the heatmap on dictated words.

### Failure Triage

1. Click the refresh button in the header, because the first load can fail while the index is still being built.
2. Click **All time** in the range picker, because a range that starts after the recording leaves its words out.
3. Check that the fixture meeting shows **Completed**, because a meeting still processing adds no meeting words.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no recording exists to fill the panels.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`search-and-insights/insights.md`](../../feature-catalog/search-and-insights/insights.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Search and insights
- Playbook ID: MUE-144
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `search-and-insights/insights.md`
