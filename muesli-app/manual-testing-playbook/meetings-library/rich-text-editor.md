---
title: "MUE-084 -- Rich text notes editor"
description: "This scenario checks Rich text notes editor for MUE-084: the notes commands give one line a heading, one word bold and two more lines a bullet marker and a checkbox marker."
version: 1.0.0.0
---

# MUE-084 -- Rich text notes editor

---

## 1. OVERVIEW

This scenario checks the notes editor inside a live meeting: the formatting commands, the style a heading and bold text get and the marker that a bullet and a checkbox line get. These commands sit on the editor itself and appear only while a meeting records, so the run starts one and stops it at the end.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is open.
- A meeting transcription model is already downloaded, so a meeting can start.
- Muesli holds the macOS Microphone permission.
- The fixture script is at hand, so the meeting you start in step 2 is a fixture recording.
- No meeting is recording.

- Feature ID: MUE-084
- Feature Name: Rich text notes editor
- Scenario Objective: The commands give the first line a large bold heading, one word bold, the third line a bullet marker and the last line a checkbox marker.
- Exact Prompt: `I want to take notes in a live meeting and shape them with the formatting buttons.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Press Command-K and check that **New meeting** carries the Command-N key cap. Press Escape, then press Command-N.
3. Click in the notes area that shows **Write notes here...**, type `Lantern Orchard notes` and press Return, type `keep the Kestrelite frames` and press Return, then type `send the supplier the new order` and press Return.
4. Click on the first line, open the menu whose help text reads **Format notes** and choose **Heading**.
5. Select `Kestrelite`, then click the icon button whose help text reads **Bold**.
6. Click on the third line, open the **Format notes** menu and choose **Bullet**.
7. Click on the empty line at the end, choose **Checkbox** from the same menu and type `check the budget`.
8. Click the **Mark** button in the meeting header, whose help text reads **Add a notes line with the current time (Command-Shift-M)**.
9. Press Command-Shift-M once.
10. Click **Stop**.

### Expected Signals

- Step 2: the action panel lists **New meeting** with its Command-N key cap, then the meeting page opens and the header shows a red dot beside a running timer once the capture starts. The notes area is empty and shows **Write notes here...**.
- Step 3: three lines appear in the notes area.
- Step 4: the first line renders larger than the rest and in bold.
- Step 5: four icon buttons appear at the top right of the notes area and `Kestrelite` turns bold.
- Step 6: the third line starts with a round `•` marker.
- Step 7: the new line starts with an empty square `☐` marker and the words you type follow it.
- Step 8: a new line starts with the current clock time in square brackets and the text cursor waits after it.
- Step 9: pressing the shortcut adds a second timed line without a click on the button.
- Step 10: the timer and the **Stop** button leave the header.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the commands give the first line a large bold heading, one word bold, the third line a `•` marker and the last line a `☐` marker.
- FAIL when a command does nothing or a line loses the marker or the style the command gave it.

### Failure Triage

1. Click inside a line before choosing a command, since the commands act on the caret or the selection.
2. Press Return at the end of a marked line and check that a fresh line keeps its marker, since the editor continues a marked line only when it holds text.
3. Check that the header shows the running recording timer, since the notes editor takes commands only while the meeting runs.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no meeting transcription model is downloaded.
- Undo: after the meeting finishes, click **Meetings** in the sidebar, select the row of the meeting you recorded, press Command-K, choose **Delete meeting…** and confirm **Delete Meeting**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/rich-text-editor.md`](../../feature-catalog/meetings-library/rich-text-editor.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-084
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/rich-text-editor.md`
