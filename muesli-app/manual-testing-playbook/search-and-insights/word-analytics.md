---
title: "MUE-146 -- Word analytics"
description: "This scenario checks Word analytics for MUE-146: the anonymous analytics switch sits in About and the local dictated word total keeps rising while it is on."
version: 1.0.0.0
---

# MUE-146 -- Word analytics

---

## 1. OVERVIEW

This scenario checks the switch that stops anonymous analytics and the on-device dictated word total that the daily batch reports. The batches leave the Mac silently at most once a day, so the send itself has no visible trace to judge. The count that feeds them is what a person can still verify after a dictation.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- **Microphone** access is granted to Muesli in the macOS privacy settings.
- The fixture script is ready to read aloud as one dictation.
- **Disable anonymous analytics** is off when the run starts.

- Feature ID: MUE-146
- Feature Name: Word analytics
- Scenario Objective: The analytics switch holds its new value and the local dictated word total rises by the words of one dictation.
- Exact Prompt: `I want to stop the anonymous analytics and still see my dictated word count go up.`

### Exact Command Sequence

1. Open Muesli and click **About** in the sidebar.
2. Find the row **Disable anonymous analytics** and note which way its switch sits.
3. Switch **Disable anonymous analytics** on and read the note under it.
4. Click **Timeline** in the sidebar.
5. Click the **words** figure and read the number under **Words dictated · all time**.
6. Click **Back to Timeline** and dictate the fixture script through the app.
7. Click the **words** figure again and read the same line.

### Expected Signals

- Step 1: the About page opens with sections of rows and a heading **Privacy** above the analytics row.
- Step 2: the switch is off and both the row and the note under it sit in one card under the **Privacy** heading.
- Step 3: the switch moves to the on position and the note beneath states that the setting stops anonymous usage and error analytics from being sent to TelemetryDeck and applies immediately on this Mac.
- Step 4: the timeline opens with its four figures in one gray line under the search field, above the day-grouped list.
- Step 5: the Insights header reads **INSIGHTS** and the line under the large number reads **Words dictated · all time** with a whole number.
- Step 6: the new dictation appears under **TODAY** in the feed.
- Step 7: the same line shows a larger number that has risen by about the words you spoke.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the switch keeps its new value and the dictated word total rises by about the words of the dictation.
- FAIL when the switch falls back to its old position, the note is missing or the dictated word total does not move after a dictation.

### Failure Triage

1. Return to **About** and check the switch again, because the setting is stored on this Mac and survives a page change.
2. Check the dictation appears under **TODAY** in **Timeline**, because a dictation that was not saved adds no words.
3. Click the refresh button in the Insights header, because the screen keeps its old snapshot until it reloads.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no dictation can be made without **Microphone** access.
- Undo: switch **Disable anonymous analytics** back to the position you noted in step 2.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`search-and-insights/word-analytics.md`](../../feature-catalog/search-and-insights/word-analytics.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Search and insights
- Playbook ID: MUE-146
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `search-and-insights/word-analytics.md`
