---
title: "MUE-106 -- Export and import templates"
description: "This scenario checks Export and import templates for MUE-106: a custom template survives an export and a delete when it is imported back."
version: 1.0.0.0
---

# MUE-106 -- Export and import templates

---

## 1. OVERVIEW

This scenario exports a custom meeting template to a JSON file, deletes it and imports it back. It then changes the imported prompt in the app and imports the same file again to check that the stored file restores the earlier prompt. Only the fixture template is used.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- No custom template named `Lantern Recap` exists.
- No file named `muesli-templates.json` exists on the Desktop.
- The Desktop is available for the exported file.

- Feature ID: MUE-106
- Feature Name: Export and import templates
- Scenario Objective: A custom template exported to a file comes back when it is imported and a second import replaces a prompt edited after the first import with the exported one.
- Exact Prompt: `I want to export my meeting templates to a file, delete one and then import the file back.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, then choose **Meetings**.
2. Under **Meeting Notes**, click **Manage Templates…**.
3. Click **New template**, type `Lantern Recap` in the **Name** field, type `List the decisions and the owner of each action.` in the **Prompt** field and click **Create template**.
4. Click **Export**. In the panel titled **Export muesli Templates**, keep the name `muesli-templates.json` and save it to the Desktop.
5. Click **OK**. Click **Delete** on the `Lantern Recap` row and confirm **Delete**.
6. Click **Import** and choose `muesli-templates.json` from the Desktop in the panel titled **Import muesli Templates**.
7. Click **OK**. Click **Edit** on the `Lantern Recap` row, change the **Prompt** to `List only the action items.` and click **Save changes**.
8. Click **Import** and choose `muesli-templates.json` from the Desktop again.

### Expected Signals

- Step 3: a `Lantern Recap` row appears with the prompt under its name.
- Step 4: `muesli-templates.json` appears on the Desktop and the **Templates** alert shows the number of exported templates.
- Step 5: the `Lantern Recap` row disappears.
- Step 6: the **Templates** alert reports 1 new template.
- Step 7: the row shows the prompt `List only the action items.`
- Step 8: the **Templates** alert reports 0 new and 1 updated and names `Lantern Recap` while the row shows the original prompt again.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the `Lantern Recap` row returns after the first import and the second import replaces the edited prompt with the exported one.
- FAIL when the imported list lacks `Lantern Recap`, a duplicate row appears or the edited prompt is still shown after the second import.

### Failure Triage

1. Open the Desktop in Finder and check that `muesli-templates.json` exists and that step 6 chose that file.
2. Quit and reopen Muesli, open **Manage Templates…** and check whether the `Lantern Recap` row is still there.
3. Click **Export** again and compare the number in the **Templates** alert with the rows in the list.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the Desktop is not available for the export file.
- Undo: Click **Delete** on each `Lantern Recap` row and confirm. Remove `muesli-templates.json` from the Desktop in Finder.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/template-export-import.md`](../../feature-catalog/summaries-and-templates/template-export-import.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-106
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/template-export-import.md`
