---
title: "MUE-148 -- Contribution milestone prompt"
description: "This scenario checks Contribution milestone prompt for MUE-148: a dictation that keeps the totals below the next milestone leaves the dashboard free of an alert."
version: 1.0.0.0
---

# MUE-148 -- Contribution milestone prompt

---

## 1. OVERVIEW

This scenario checks that the milestone alert stays away while the all-time totals sit below the next milestone, and that the totals it reads still move after a dictation. The alert appears only once a total crosses a stored milestone of one thousand dictated words or twenty-five meetings, so the alert itself, its buttons and its dismissal are out of reach in a short run. The library state that keeps it away is what this run can judge.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- **Microphone** access is granted to Muesli in the macOS privacy settings.
- The library holds fewer than 1,000 dictated words and fewer than 25 meetings.
- No milestone alert is on screen when the run starts.
- The fixture script is ready to read aloud as one dictation.

- Feature ID: MUE-148
- Feature Name: Contribution milestone prompt
- Scenario Objective: The dashboard shows no milestone alert below the next milestone and keeps counting the dictated words.
- Exact Prompt: `I want to be sure the app does not ask me for anything until I have actually reached a milestone.`

### Exact Command Sequence

1. Open Muesli and click **Timeline** in the sidebar.
2. Read the **words** figure and the **meetings** figure in the gray line under the search field.
3. Click the **words** figure and read the number under **Words dictated · all time**.
4. Click **Back to Timeline**.
5. Dictate the fixture script through the app and watch the dashboard for an alert.
6. Click **Timeline** in the sidebar and find the new dictation in the feed.
7. Click the **words** figure and read the same line.

### Expected Signals

- Step 1: the timeline shows its four figures in one gray line under the search field, above the day-grouped list.
- Step 2: the **words** figure shows a number below 1,000 and the **meetings** figure a number below 25.
- Step 3: the line under the large number reads **Words dictated · all time**.
- Step 5: no alert appears over the dashboard.
- Step 6: the dictation sits under **Today** in the feed with the words you spoke.
- Step 7: the number is larger than the one you read in step 3.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when no alert appears below the next milestone and the all-time word total rises by the words of the dictation.
- FAIL when an alert appears while the library holds fewer than 1,000 dictated words and fewer than 25 meetings, or the all-time word total does not move.

### Failure Triage

1. Look at the dashboard again a few seconds later, because the alert follows a refresh of the history totals.
2. Quit Muesli and reopen it, because an alert dismissed in this launch stays hidden until the next launch.
3. Check **meetings** as well, because the meeting milestone is 25 and a library above it raises a meeting alert instead.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the library already holds 1,000 dictated words or 25 meetings.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`search-and-insights/contribution-milestone.md`](../../feature-catalog/search-and-insights/contribution-milestone.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Search and insights
- Playbook ID: MUE-148
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `search-and-insights/contribution-milestone.md`
