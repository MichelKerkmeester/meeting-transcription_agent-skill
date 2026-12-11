---
title: "MUE-080 -- Meeting folders"
description: "This scenario checks Meeting folders for MUE-080: a new folder starts empty, takes a moved meeting and gives the meeting back when it is deleted."
version: 1.0.0.0
---

# MUE-080 -- Meeting folders

---

## 1. OVERVIEW

This scenario checks a new folder in the Meetings section of the sidebar and the **Move to folder…** action that puts a meeting into it. The folder count and the folder page are how a long library stays sorted. Deleting a folder must never take the meetings with it.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- The fixture recording is in the library with the title `Lantern Orchard check-in` and sits in no folder. Record the fixture script through the app if no such recording is there yet and set that title on the meeting.
- No meeting folder named `Lantern Orchard` exists.

- Feature ID: MUE-080
- Feature Name: Meeting folders
- Scenario Objective: A new folder shows an empty page and a count of `0`. Moving the meeting into it raises the count to `1` and deleting the folder leaves the meeting in the library.
- Exact Prompt: `I want to put a meeting into a new folder and then remove the folder again.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Click the **New Meeting Folder** button in the Meetings sidebar row.
3. Click the sidebar field that shows `New Folder`, type `Lantern Orchard` to replace it and press Return.
4. Read the page under the sidebar.
5. Click **All Meetings** in the sidebar.
6. Click the `Lantern Orchard check-in` row, press Command-K and choose **Move to folder…**, then choose `Lantern Orchard`.
7. Click the `Lantern Orchard` row in the sidebar.
8. Right-click the `Lantern Orchard` row, choose **Delete** and confirm with **Delete**.

### Expected Signals

- Step 3: a folder row named `Lantern Orchard` appears under **Meetings** in the sidebar with a count of `0`.
- Step 4: the scope menu at the right of the search field reads `Lantern Orchard` and the page shows **No meetings in this folder**.
- Step 6: the meeting row keeps its place in the list and gains the folder name `Lantern Orchard` after its title.
- Step 7: the count beside the folder row reads `1` and the page lists the `Lantern Orchard check-in` row.
- Step 8: an alert asks about the folder and the folder then leaves the sidebar. The meeting is still listed under **All Meetings** with no folder name on its row.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the folder count goes from `0` to `1` as the meeting moves in and deleting the folder leaves the meeting listed without a folder name on its row.
- FAIL when the count never changes, the folder page does not list the moved meeting or deleting the folder takes the meeting out of the library.

### Failure Triage

1. Look for a second `New Folder` row in the sidebar, since each click on **New Meeting Folder** creates another folder.
2. Click **All Meetings**, or pick **All meetings** in the scope menu, and read the folder name on the meeting row, since a row hides its folder while its own folder is the scope you are on.
3. Reopen the folder row after a moment, since the sidebar count follows the meeting list.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording is missing from the library.
- Undo: Nothing to undo when every step finishes, because the last step deletes the folder. If a step stops earlier, right-click the `Lantern Orchard` row in the sidebar, choose **Delete** and confirm with **Delete**, then check the meeting is back under **All Meetings**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/meeting-folders.md`](../../feature-catalog/meetings-library/meeting-folders.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-080
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/meeting-folders.md`
