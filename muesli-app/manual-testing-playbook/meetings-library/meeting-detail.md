---
title: "MUE-082 -- Meeting detail view"
description: "This scenario checks Meeting detail view for MUE-082: one meeting page shows a slim header, copies what it shows on Return, lists every action under Command-K and goes back on Escape."
version: 1.0.0.0
---

# MUE-082 -- Meeting detail view

---

## 1. OVERVIEW

This scenario checks the slim header of one meeting page, the action bar on its bottom edge and the Command-K action panel that holds the actions the header buttons used to carry. It also checks that Return copies the document the switch shows and that Escape goes back, which is the quickest way to see that the page agrees with itself.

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
- Scenario Objective: The header shows the crumb, the title and a gray line with the start time and the length. Return copies the shown document, Option-Command-1 and Option-Command-2 swap it, Command-K lists every action and Escape goes back.
- Exact Prompt: `I want to read one meeting and drive its page from the keyboard.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Select the row of `Lantern Orchard check-in` and press Return.
3. Read the top of the page and the bar along the bottom edge.
4. Click an empty part of the page, press Return and read the bar.
5. Press Option-Command-1 and read the pane and the bar.
6. Press Command-K, read the panel, type `export` and read what is left, then press Escape twice.
7. Press Escape.

### Expected Signals

- Step 2: the list is replaced by the meeting page.
- Step 3: a small crumb reads **Meetings ›** with an `esc` key cap, the title sits under it and a gray line below shows the calendar date and time and a length. On the right the **Notes** and **Transcript** switch carries `⌥⌘1` and `⌥⌘2` key caps; **Transcript** is selected and speaker bubbles fill the pane. No Resume, Export, folder, people, template, Regenerate or Copy button shows. The bar reads **Transcript** with a word count on the left and **Copy transcript** with a Return key cap, **Ask** `⌘J` and **Actions** `⌘K` on the right.
- Step 4: the bar shows **Copied the transcript** for about three seconds.
- Step 5: the pane shows the meeting title as a large heading with the transcript text below it, and the bar's Return action reads **Copy notes**.
- Step 6: the panel lists **Copy notes** `⇧⌘C`, **Show notes**, **Show transcript**, **Ask about this meeting**, then **Export…** `⌘E`, **Regenerate notes** `⌘R`, **Regenerate with…**, **Change template…** `⌘T`, **Edit notes**, then **Rename…**, **Move to folder…** `⇧⌘M`, **Edit people…** `⇧⌘P`, and **Delete meeting…** `⌃X` last in coral. Typing `export` leaves **Export…** alone. The first Escape clears nothing and closes the panel, the second does nothing on the page.
- Step 7: the meeting list comes back.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the header is the crumb, the title, the gray line and the switch alone, Return copies the shown document with a toast, the key caps swap the document, the panel lists the former header actions with their keys and Escape goes back.
- FAIL when an old header button is still drawn, Return copies the other document or nothing, a listed key does nothing, or Escape stays on the page while no field holds the keyboard.

### Failure Triage

1. Click an empty part of the page before Return or Escape, since the title field keeps both keys while it holds the caret.
2. Check whether the meeting was summarized earlier, since a summarized meeting opens on **Notes** and its Return action is **Copy notes**.
3. Widen the window past 600 points, since a narrower window keeps the compact quick notes header with its own buttons.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording is missing from the library.
- Undo: Nothing to undo, because the scenario only reads the page and copies its text to the clipboard.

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
