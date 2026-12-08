---
title: "MUE-082 -- Meeting detail view"
description: "This scenario checks Meeting detail view for MUE-082: one meeting page shows its title, time, length and word count and switches between notes and transcript."
version: 1.0.0.0
---

# MUE-082 -- Meeting detail view

---

## 1. OVERVIEW

This scenario checks the top of one meeting page and the control that switches its content between notes and transcript. It also checks that the export menu names the item that matches the chosen segment, which is the quickest way to see that the page agrees with itself.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- The fixture recording is in the library with the title `Lantern Orchard check-in` and it is finished. Record the fixture script through the app if no such recording is there yet and set that title on the meeting.
- That meeting was never summarized, so its notes still hold the transcript.
- No folder holds that meeting.
- No person is attached to that meeting.

- Feature ID: MUE-082
- Feature Name: Meeting detail view
- Scenario Objective: The meeting page shows the start time, the length and the word count. The notes and transcript segments then swap the pane and the first export item follows the segment.
- Exact Prompt: `I want to read one meeting and see what its page tells me about it.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Click the row of `Lantern Orchard check-in`.
3. Read the top of the page.
4. Read which segment is selected, then open the **Export** menu and read its first item, then press Escape.
5. Click **Notes** and read the pane.
6. Open the **Export** menu again, read its first item and press Escape.

### Expected Signals

- Step 2: the list is replaced by the meeting page.
- Step 3: the title sits large at the top and a line below it shows the calendar date and time, a length and a count of words. The back button reads **Back to Meetings** and the strip below holds a folder control reading **Add to folder** next to a people control reading **Add people**.
- Step 4: **Transcript** is the selected segment and a stack of speaker bubbles fills the pane. The first export item reads **Export Transcript**.
- Step 5: the pane shows the meeting title as a large heading with the transcript text below it.
- Step 6: the first export item reads **Export Notes**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the header shows the start time, the length and the word count, the segment swaps speaker bubbles for notes and the first export item matches the segment.
- FAIL when a header line is missing, switching the segment leaves the content unchanged or the first export item does not follow the segment.

### Failure Triage

1. Widen the window, since the header and the controls stack into two rows in a narrow one.
2. Check whether the meeting was summarized earlier, since a summarized meeting opens on **Notes**.
3. Quit and reopen Muesli and open the row again, since the page can hold text from the previous visit.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording is missing from the library.
- Undo: Nothing to undo, because the scenario only reads the page and leaves the **Notes** segment selected.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/meeting-detail.md`](../../feature-catalog/meetings-library/meeting-detail.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-082
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/meeting-detail.md`
