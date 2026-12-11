---
title: "MUE-179 -- Import from Granola"
description: "This scenario checks Import from Granola for MUE-179: a Granola CSV adds its document as a meeting in the Granola folder and a second import of the same file skips it."
version: 1.0.0.0
---

# MUE-179 -- Import from Granola

---

## 1. OVERVIEW

This scenario checks that the Granola import sheet reads a CSV export and adds its document as one meeting in a folder named **Granola**. It also checks that importing the same file again reports the meeting as already present. The import is the way a Granola document reaches the library.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is open and nothing is being recorded.
- No meeting from a Granola import is in the library.
- No file named `lantern-orchard.csv` is on your Desktop.

- Feature ID: MUE-179
- Feature Name: Import from Granola
- Scenario Objective: A Granola CSV import adds its document as one meeting in the **Granola** folder and a repeat import of the same file reports the meeting as already there.
- Exact Prompt: `I want to bring one old Granola meeting into muesli from its CSV export and see that a second import of that file does not add it twice.`

### Exact Command Sequence

1. In TextEdit choose Format, then Make Plain Text and type the first line `document_id,user_email,document_title,workspace_name,document_created,summary,notes,transcript`.
2. On the second line type `11111111-2222-3333-4444-555555555555,,Lantern Orchard check-in,Lantern Orchard,DATE,We keep the Kestrelite frames and move to the south path.,,` and put a past date and time in place of `DATE`, written as `YYYY-MM-DDTHH:MM:SSZ`.
3. Save the file on your Desktop as `lantern-orchard.csv`.
4. Open Muesli, click **Meetings** in the sidebar, press Command-K and choose **Import from Granola…**.
5. In the sheet titled **Import from Granola**, click **Choose ZIP or CSV…** and pick `lantern-orchard.csv`.
6. Check the preview and click **Import 1 meetings**.
7. Click **Done**, then press Command-K again and choose **Import from Granola…**.
8. Click **Choose ZIP or CSV…**, pick the same file and click **Import 1 meetings**.
9. Read the message at the top of the sheet.

### Expected Signals

- Step 5: the sheet lists one document named `Lantern Orchard check-in` with `Lantern Orchard` under it. A button reading **Import 1 meetings** appears at the bottom.
- Step 6: the sheet reports **Your meetings have been imported.** and the only button left reads **Done**.
- Step 7: the sidebar shows a **Granola** folder and the **All Meetings** list holds the new row.
- Step 9: the sheet reports **These meetings are already in muesli.**

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the first import adds one meeting in the **Granola** folder and the second import reports that the meeting is already there.
- FAIL when the first import reports nothing imported or the second import adds a second copy of the meeting.

### Failure Triage

1. Check that the first CSV line holds the eight column names and that the second line holds eight values.
2. Check that the date value ends in `Z`, because a date without a time zone fails the file.
3. Open the **All Meetings** list and check that the imported row carries the **Imported from Granola** badge, because a hand-made meeting carries none.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the CSV file is not accepted as a Granola export.
- Undo: open the **Granola** folder, select the imported row, press Command-K and choose **Delete meeting…**, then confirm in the **Delete Meeting** alert. Right-click the empty **Granola** folder, choose **Delete** and confirm. Delete `lantern-orchard.csv` from the Desktop.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`export-and-hooks/granola-import.md`](../../feature-catalog/export-and-hooks/granola-import.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Export and hooks
- Playbook ID: MUE-179
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `export-and-hooks/granola-import.md`
