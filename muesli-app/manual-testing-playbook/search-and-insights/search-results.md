---
title: "MUE-142 -- Search results view"
description: "This scenario checks Search results view for MUE-142: the dictation and meeting matches behind its two tabs answer to one search word, though no control in this build opens the view."
version: 1.0.0.0
---

# MUE-142 -- Search results view

---

## 1. OVERVIEW

This scenario checks the two match lists that the search results view joins: a dictation whose own text holds a search word and a meeting whose transcript holds it. The view opens only while a search query is active and no control in this build sets one, so the run checks the same two matches in the global search panel and names the gap. It matters because both lists are what a person reads to decide which record to open.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- **Microphone** access is granted to Muesli in the macOS privacy settings.
- A dictation exists that holds the word `Kestrelite`: record the fixture words by voice through the app.
- The fixture recording exists in the library and its meeting shows **Completed**.

- Feature ID: MUE-142
- Feature Name: Search results view
- Scenario Objective: A dictation match and a meeting match for one search word are both visible and both open their record.
- Exact Prompt: `I want to search my dictations and my meetings for one word and open what I find.`

### Exact Command Sequence

1. Open Muesli and click **Search** in the sidebar.
2. Type `Kestrelite` into the field whose placeholder reads **Search all history…**.
3. Choose **Dictations** in the scope menu right of the field and read the first row, then double-click it.
4. Click **Copy text** in the preview and paste into TextEdit.
5. Click **Back to results**, choose **Meetings** in the scope menu and double-click the fixture meeting row.
6. Read the page that opens.

### Expected Signals

- Step 2: the list holds at least one row with the waveform icon of a dictation and at least one with the two-person icon of a meeting.
- Step 3: the scope menu reads **Dictations**, the list holds dictation rows only, and the first row is one line with the text, the app and the date and time of the dictation.
- Step 4: the preview shows the dictated text with **Copy text**, and the paste into TextEdit shows the same text.
- Step 5: the scope menu reads **Meetings** and the list holds meeting rows only.
- Step 6: the meeting page opens with the transcript of the fixture script on it.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dictation copy carries the dictated text and selecting the meeting row opens that meeting page.
- FAIL when the **Dictations** or **Meetings** scope leaves rows of the other kind in the list, the copied text is empty or belongs to another dictation or the meeting row opens no meeting page.

### Failure Triage

1. Choose **All** in the scope menu and check that both the dictation row and the meeting row are there, so the query itself works.
2. Check the meeting shows **Completed** in **Meetings**, because a meeting still processing has no transcript to match.
3. Type the word in lower case, because the panel matches without regard to case and a mismatch points at the stored text.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the two-tab results view needs a search query that no control in this build sets.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`search-and-insights/search-results.md`](../../feature-catalog/search-and-insights/search-results.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Search and insights
- Playbook ID: MUE-142
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `search-and-insights/search-results.md`
