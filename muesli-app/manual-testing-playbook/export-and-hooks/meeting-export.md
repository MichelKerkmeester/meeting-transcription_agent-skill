---
title: "MUE-176 -- Export a meeting"
description: "This scenario checks Export a meeting for MUE-176: the notes and the whole meeting leave the app as a Markdown file and as a PDF that open by themselves."
version: 1.0.0.0
---

# MUE-176 -- Export a meeting

---

## 1. OVERVIEW

This scenario checks that the Export menu on an open meeting writes the notes and the whole meeting to files you pick and that each saved file opens by itself. It also checks the format control in the save panel and the muesli footer in the PDF. Export is how a meeting leaves the app for a report or a shared file.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- A fixture recording of the fixture script is in the library.
- That recording is finished and nothing is being recorded.

- Feature ID: MUE-176
- Feature Name: Export a meeting
- Scenario Objective: **Export…** in the action panel writes the notes as a Markdown file and the whole meeting as a PDF and each saved file opens by itself.
- Exact Prompt: `I want to save my meeting notes as a Markdown file and the whole meeting as a PDF that I can send on.`

### Exact Command Sequence

1. Open Muesli and click **Meetings** in the sidebar.
2. Open the fixture recording from the meeting list.
3. Click **Notes** in the switch at the top right, then press Command-E and choose **Export notes**.
4. Choose **Markdown** in the **Format:** control of the save panel and click Save.
5. Read the first lines of the file that opens by itself.
6. Switch back to Muesli, click **Transcript** in the switch at the top right, press Command-E and choose **Export full meeting**.
7. Leave **PDF** in the **Format:** control of the save panel and click Save.
8. Read the PDF that opens by itself.

### Expected Signals

- Step 3: a save panel opens and its name field ends in `-notes.pdf`.
- Step 4: the name field ends in `-notes.md` once you choose **Markdown**.
- Step 5: the file starts with a `#` line that holds the meeting title, then a **Date:** line, a **Duration:** line and a **Words:** line, then the notes.
- Step 6: the panel page lists **Export transcript** while **Transcript** is showing.
- Step 7: the name field ends in `.pdf` and carries no `-notes` part.
- Step 8: the first page starts with the meeting title and the header lines.
- Step 8: the body holds a **Raw Transcript** heading with the script words and every page carries **Exported with muesli** at the bottom.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when each saved file opens by itself, holds the meeting title with a **Date:** line and holds the document you picked in the menu.
- FAIL when a saved file is empty or opens only by hand or holds another document than the one you picked.

### Failure Triage

1. Check the switch at the top right before you press Command-E, because the first item of the export page follows it.
2. Check **Markdown** is still chosen in the **Format:** control, because the panel starts on **PDF**.
3. Open the saved file from the folder you picked and check that it is not empty.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording is missing from the library.
- Undo: delete the exported `.md` file and the exported `.pdf` file from the folder you picked.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`export-and-hooks/meeting-export.md`](../../feature-catalog/export-and-hooks/meeting-export.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Export and hooks
- Playbook ID: MUE-176
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `export-and-hooks/meeting-export.md`
