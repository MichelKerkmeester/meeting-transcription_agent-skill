---
title: "MUE-140 -- Formatting by app settings"
description: "This scenario checks Formatting by app settings for MUE-140: an app rule is added, styled with a template, saved as a named template and removed again."
version: 1.0.0.0
---

# MUE-140 -- Formatting by app settings

---

## 1. OVERVIEW

This scenario walks the **App Formatting** section from an empty list to a saved template. It checks the app picker, the template menu, the two style controls, the preview and the template list. This section is the only place these rules are edited.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- No template of your own is saved, so **My templates** holds only the one this run saves.
- Muesli is installed and open.
- No **App Formatting** rule exists for TextEdit.
- No saved template is named `Lantern style`.

- Feature ID: MUE-140
- Feature Name: Formatting by app settings
- Scenario Objective: A TextEdit rule takes the **Lowercase chat** template, shows its preview, saves a named template and removes it again.
- Exact Prompt: `I want to give one app a lowercase writing style and keep that style as a template I can reuse.`

### Exact Command Sequence

1. Click **Settings**, choose **Dictations** and scroll to **App Formatting**. Read the line under the heading.
2. Click **Add App…**.
3. In the panel, press Cmd+Shift+G, type `/System/Applications` and press Return, then choose TextEdit and click **Add App**.
4. In the TextEdit row, open the **Template** menu and choose **Lowercase chat**.
5. Open **Customize style** and read the two controls and the **Preview**.
6. Click **Save as Template…**, type `Lantern style` into **Template name** and click **Save Template**.
7. Read the right side of the TextEdit row and the **My templates (1)** group.
8. Open **My templates (1)** and click **Remove** next to `Lantern style`.

### Expected Signals

- Step 1: the section reads **Set a writing style for each app.** and shows **Add App…**.
- Step 3: a TextEdit row appears expanded and shows **Original** on its right.
- Step 4: the **Preview** becomes lowercase and the TextEdit row header reads **Lowercase chat**.
- Step 5: **Capitalization** reads **All lowercase** and **Final period** reads **Remove final period**.
- Step 6: the sheet reads **Save a writing template** and holds a **Template name** field.
- Step 7: the row shows `Lantern style` and the section shows **My templates (1)**.
- Step 8: the group disappears and the row shows **Lowercase chat**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the TextEdit rule takes **Lowercase chat**, the preview follows it and `Lantern style` can be saved and removed.
- FAIL when the app cannot be added, the **Template** menu does not change the preview or the saved template is missing from **My templates**.

### Failure Triage

1. Check that the TextEdit row is expanded, because **Customize style** hides the two style controls.
2. Check that the name is not `Lowercase chat`, which repeats a built-in template.
3. Reopen the section and check whether the rule and the saved template survived.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the file panel cannot reach TextEdit.
- Undo: In **App Formatting**, open the TextEdit row and click **Remove App**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcript-cleanup/app-formatting-settings.md`](../../feature-catalog/transcript-cleanup/app-formatting-settings.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcript cleanup
- Playbook ID: MUE-140
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcript-cleanup/app-formatting-settings.md`
