---
title: "MUE-105 -- Templates manager"
description: "This scenario checks Templates manager for MUE-105: a custom template is created, exported, imported again with no change and then deleted."
version: 1.0.0.0
---

# MUE-105 -- Templates manager

---

## 1. OVERVIEW

The templates manager creates, edits, deletes, exports and imports custom meeting templates. This scenario creates one custom template, writes it to a file, reads the same file back and removes the template again. In this fork the import merges by name, so a file that already matches the list changes nothing.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No custom template is named `Orchard recap`.
- A folder is ready to hold the exported file.

- Feature ID: MUE-105
- Feature Name: Templates manager
- Scenario Objective: A new custom template shows in the list, survives a round trip through an exported file and disappears again on delete.
- Exact Prompt: `I want to make my own meeting template and keep a copy of it in a file.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar, press Command-K and choose **Meeting templates…** in the action panel.
2. Click **New template**.
3. Type `Orchard recap` into the **Name** field.
4. Click the **Prompt** box and type `## Lantern Budget`, then a new line and `## Path Decision`.
5. Click **Create template**.
6. Click **Export**, keep the name `muesli-templates.json` and save it into the prepared folder, then click **OK** in the alert titled **Templates**.
7. Click **Import**, choose that same file and click **Import**.
8. Read the message in the alert titled **Templates** and click **OK**.
9. Click **Delete** on the `Orchard recap` row and click **Delete** in the confirmation.

### Expected Signals

- Step 1: the action panel lists **Meeting templates…** and choosing it opens a panel with the heading **Manage Templates**.
- Step 2: a **Name** field and a **Prompt** box appear with a **Create template** button.
- Step 5: a row named `Orchard recap` appears in the list with the first lines of its prompt.
- Step 6: the file `muesli-templates.json` appears in the folder and an alert titled **Templates** appears.
- Step 7: a file panel titled **Import muesli Templates** appears.
- Step 8: the message reads **All templates were already present.**
- Step 9: the `Orchard recap` row is gone from the list.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the row appears after **Create template**, the file is written, the import of that same file reports **All templates were already present.** and **Delete** removes the row
- FAIL when the new template does not appear, no file is written, the import adds a second row with the same name or changes the template, or the row survives the delete

### Failure Triage

1. Open the exported file in a text editor and check that the name `Orchard recap` appears in it.
2. Press Command-K, choose **Meeting templates…** and check the list.
3. Quit muesli, open it again and check the list once more.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no folder is available to hold the exported file.
- Undo: click **Delete** on the `Orchard recap` row and confirm, then move the exported file to the Trash.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/templates-manager.md`](../../feature-catalog/summaries-and-templates/templates-manager.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-105
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/templates-manager.md`
