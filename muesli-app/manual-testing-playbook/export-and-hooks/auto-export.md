---
title: "MUE-177 -- Automatic Markdown export"
description: "This scenario checks Automatic Markdown export for MUE-177: a finished meeting lands in the chosen folder and a second export of the same meeting replaces that file instead of adding a copy."
version: 1.0.0.0
---

# MUE-177 -- Automatic Markdown export

---

## 1. OVERVIEW

This scenario checks that automatic export writes a completed meeting to the chosen folder as a Markdown file. It also checks that recording more of the same meeting replaces its earlier export file rather than leaving a numbered copy. The replacement rule is this fork's change, so the run watches the folder after a resumed recording.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is open.
- Muesli has Microphone access in System Settings.
- A transcription model is downloaded and a fixture recording of the fixture script is in the library.
- **Auto-export meetings** is off and no export folder is set for this run.

- Feature ID: MUE-177
- Feature Name: Automatic Markdown export
- Scenario Objective: One completed meeting writes one Markdown file to the chosen folder and a second completion of the same meeting replaces that file.
- Exact Prompt: `I want each finished meeting to land in a folder as a Markdown file and a later recording of the same meeting to update that file instead of adding a second one.`

### Exact Command Sequence

1. Open Muesli and click **Settings** in the sidebar.
2. Choose **Meetings** at the top of Settings.
3. Turn on **Auto-export meetings**, then check that **Content** reads **Notes** and **File format** reads **Markdown**.
4. Click the folder button whose help text reads **Choose destination folder** and make a new empty folder named `lantern-exports` on your Desktop.
5. Click **Meetings** in the sidebar, then double click the row of the fixture recording to open it.
6. Press Shift-Command-R to resume, say two lines of the fixture script and click **Stop**.
7. When the meeting is idle again, look in `lantern-exports` and read the file name.
8. Press Shift-Command-R to resume, say one line of the script and click **Stop**.
9. When the meeting is idle again, look in `lantern-exports` once more.

### Expected Signals

- Step 3: the **Destination folder**, **Content** and **File format** rows appear under the switch.
- Step 4: the folder row shows the path of `lantern-exports`.
- Step 6: the meeting leaves its recording controls and returns to its notes.
- Step 7: exactly one file ends in `-notes.md`. Its name starts with the date the meeting started, written as `YYYY-MM-DD`, and then the meeting title in lower case.
- Step 9: the folder still holds that one file for the meeting and its modification time is just after the second **Stop**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the first stop writes one `-notes.md` file to `lantern-exports` and the second stop leaves that same file, updated.
- FAIL when no file appears or the second stop adds a second file beside the first instead of replacing it.

### Failure Triage

1. Open the file and check that it holds the meeting title and a **Date:** line, so it is a real export and not another file.
2. Check that **Auto-export meetings** is still on and the **Destination folder** row still names `lantern-exports`.
3. Check that nothing opened the file in an editor, because a file that changed after the export is never replaced.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example microphone access is denied for Muesli.
- Undo: turn off **Auto-export meetings**, click the x whose help text reads **Clear destination folder**, delete the `lantern-exports` folder with its files and delete the fixture recording.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`export-and-hooks/auto-export.md`](../../feature-catalog/export-and-hooks/auto-export.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Export and hooks
- Playbook ID: MUE-177
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `export-and-hooks/auto-export.md`
