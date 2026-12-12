---
title: "MUE-083 -- Meeting notes editing"
description: "This scenario checks Meeting notes editing for MUE-083: a checkbox line typed into the notes renders as a checkbox row and survives a reopen."
version: 1.0.0.0
---

# MUE-083 -- Meeting notes editing

---

## 1. OVERVIEW

This scenario checks how a meeting's notes are drawn from Markdown and that an edit made in the notes editor is kept by the meeting. The fixture meeting was never summarized, so its notes are the title and the transcript, which makes the added line easy to spot.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- The fixture recording is in the library with the title `Lantern Orchard check-in` and it is finished. Record the fixture script through the app if no such recording is there yet and set that title on the meeting.
- That meeting was never summarized, so its notes still hold the transcript. It is one of your ten newest meetings, so step 8 lists it.
- The `muesli-cli` binary is available as the root playbook describes.

- Feature ID: MUE-083
- Feature Name: Meeting notes editing
- Scenario Objective: A checkbox line typed into the notes shows as a checkbox row and stays there after the meeting is reopened while the command reports `structured_notes`.
- Exact Prompt: `I want to add a checkbox line to a meeting's notes and find it there later.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Click the row of `Lantern Orchard check-in`.
3. Click **Notes** in the switch at the top right, or press Option-Command-1.
4. Press Command-K and choose **Edit notes**.
5. Click at the end of the text, press Return and type `- [ ] send the supplier the new order`.
6. Click the button that now reads **Done**.
7. Click **Meetings ›** at the top, then click the row again and read the end of the notes.
8. Run `muesli-cli meetings list --limit 10` and read the entry for `Lantern Orchard check-in`.
9. Read the row of controls above the notes.
10. Click the square in front of `send the supplier the new order`.
11. Click **Meetings ›** at the top, then click the row again and read the last line.
12. Click the square in front of that line again.
13. Click **Meetings ›** at the top, then click the row again and read the last line.

### Expected Signals

- Step 3: the pane shows the meeting title as a large heading and the transcript text below it.
- Step 4: the pane becomes a plain text area holding the same notes. A checkmark button labelled **Done** appears above it, with an `⌥⌘E` key cap.
- Step 6: the pane returns to styled text and its last line shows a small empty square followed by the words you typed.
- Step 7: after reopening, the square and the words are still the last line.
- Step 8: the command exits with status `0`, and its JSON output shows `notesState` as `structured_notes` for `Lantern Orchard check-in`.
- Step 9: no row of controls sits above the notes: the template, Regenerate and Copy moved to the action bar and the Command-K panel, where **Regenerate notes** is greyed out when the summary provider in Settings is not set up. No **AI notes / My notes** switch shows, because nothing was typed during this recording.
- Step 10: the empty square fills with a tick and the words stay as they were.
- Step 11: the last line still carries the tick, so the click saved the notes.
- Step 12: the tick leaves and the square is empty again.
- Step 13: the last line still shows an empty square.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the typed line renders as a checkbox row and is still there after reopening while the command reports the meeting as `structured_notes`.
- FAIL when the line renders as plain text, disappears after reopening or the command still reports `raw_transcript_fallback`.

### Failure Triage

1. Click **Notes** again and read the pane, since the transcript segment can stay in front of the notes.
2. Reopen the meeting from the list and read the end of the notes, since the save can lag a second behind **Done**.
3. Check the line starts with `- [ ] ` exactly, since any other marker renders as plain text.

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
| [`meetings-library/meeting-notes.md`](../../feature-catalog/meetings-library/meeting-notes.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-083
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/meeting-notes.md`
