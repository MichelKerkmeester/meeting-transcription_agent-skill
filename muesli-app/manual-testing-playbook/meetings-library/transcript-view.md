---
title: "MUE-085 -- Meeting transcript view"
description: "This scenario checks Meeting transcript view for MUE-085: a finished meeting opens on its transcript with speaker bubbles and keeps a line added to the end."
version: 1.0.0.0
---

# MUE-085 -- Meeting transcript view

---

## 1. OVERVIEW

This scenario checks the transcript side of a finished meeting: the bubbles, the speaker label above each one and an edit that survives a reopen. The fixture meeting was never summarized, so the page opens on the transcript and the added line sits at the end of the text.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- The fixture recording is in the library with the title `Lantern Orchard check-in` and it is finished. Record the fixture script through the app if no such recording is there yet and set that title on the meeting.
- That meeting was never summarized, so it has no written notes of its own.
- One more meeting in the library holds typed notes and no transcript.

- Feature ID: MUE-085
- Feature Name: Meeting transcript view
- Scenario Objective: The page opens on **Transcript** with one bubble per line. A line typed into the transcript editor is still the last bubble after reopening.
- Exact Prompt: `I want to read a meeting transcript and add a line to the end of it.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Click the row of `Lantern Orchard check-in`.
3. Read the segmented control and the first bubble.
4. Open the menu with three dots whose help text reads **More actions** and choose **Edit Transcript**.
5. Press Return at the end of the text and type `We keep the Kestrelite frames.`
6. Click the button that now reads **Done**.
7. Click **Back to Meetings**, then click the row again.
8. Read the last bubble.
9. Press Command F and read the bar above the transcript.
10. Type `Kestrelite` into the field whose placeholder reads **Find in transcript**.
11. Press Return twice.
12. Press Escape.
13. Move the pointer over the clock time at the right of a line that continues a speaker's run, then click it.
14. Click **Back to Meetings**, open the meeting that holds notes and no transcript, and press Command F.

### Expected Signals

- Step 3: **Transcript** is the selected segment and the pane holds a stack of bubbles. Each bubble carries a small line above it with a speaker label and a clock time.
- Step 4: the pane becomes a plain text area holding the transcript. A checkmark button labelled **Done** appears in the header.
- Step 6: the bubbles return and the last one holds the words you typed.
- Step 7: the meeting page opens again on the **Transcript** segment.
- Step 8: the last bubble still holds the words you typed, with no label above it.
- Step 9: a bar above the transcript holds the search field, a counter, a previous button, a next button and a menu that reads **All speakers**, and the field takes the keyboard focus.
- Step 10: the counter reads a position such as **1 of 2** and every matching row carries a tint.
- Step 11: the counter steps to the next match and wraps around after the last one.
- Step 12: the field empties and the tint leaves the rows.
- Step 13: the saved audio starts at that line's moment and the line the audio has reached is tinted.
- Step 14: the global search panel opens, because that meeting has no transcript to search.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the meeting opens on **Transcript** with a bubble per recorded line and the line added in the editor is still the last bubble after a reopen.
- FAIL when the page opens on **Notes**, the pane shows no bubbles or the added line is gone after the reopen.

### Failure Triage

1. Click **Transcript** again, since the page keeps whichever segment you choose once the notes segment is opened.
2. Read the last line of the text in the editor, since a stray colon turns the words before it into a speaker label.
3. Quit and reopen Muesli and open the row again, since an old page can show the text from the previous visit.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording is missing from the library.
- Undo: click the trash button that appears on the `Lantern Orchard check-in` row while the pointer is over it and confirm **Delete**, so the edited fixture recording leaves the library.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/transcript-view.md`](../../feature-catalog/meetings-library/transcript-view.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-085
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/transcript-view.md`
