---
title: "MUE-104 -- Meeting note templates"
description: "This scenario checks Meeting note templates for MUE-104: a template chosen as the default and a template chosen on a meeting both decide the sections of the notes."
version: 1.0.0.0
---

# MUE-104 -- Meeting note templates

---

## 1. OVERVIEW

A template hands the summary model the sections the notes must follow. This scenario checks the default template row, the template menu of a finished meeting and the headings of the notes after a template is applied twice. A meeting saved by an older version keeps a stored prompt without its name, and that state cannot be created from the app.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend

Preconditions:
- Muesli is installed and open.
- A ChatGPT account is signed in and the **Summary backend** row reads **ChatGPT**.
- The fixture recording of the fixture script is in the library with its notes.
- The name in the **Default template** row is noted before step 2.

- Feature ID: MUE-104
- Feature Name: Meeting note templates
- Scenario Objective: The default template row holds a chosen built-in template and applying another built-in template to the fixture recording rewrites its notes with the sections of that template.
- Exact Prompt: `I want my meeting notes to follow the sections of a template I choose.`

### Exact Command Sequence

1. Click **Settings** in the sidebar and click **Meetings** in the row of settings sections.
2. In **Meeting Notes**, note the name in the **Default template** row, open its menu and choose **Stand-Up**.
3. Click **Meetings** in the sidebar and open the fixture recording.
4. Press Command-T, which opens **Change template** in the action panel.
5. Choose **Stand-Up** under **Built-in templates**.
6. Press Command-K and read the notes actions, then press Command-R.
7. Wait until the notes stop changing and read the headings of the notes.
8. Press Command-K, choose **Regenerate with…** and then the entry that starts with **Use Settings**, then read the headings again.

### Expected Signals

- Step 2: the **Default template** row shows `Stand-Up`.
- Step 4: the panel page starts with **Auto** and then lists **Built-in templates** with **Stand-Up** in it.
- Step 5: the panel closes and the bar shows **Stand-Up chosen. Apply it with ⌘R** for a few seconds.
- Step 6: the summary entry reads **Apply template** with `⌘R`, and Command-R starts the run.
- Step 7: the notes carry the headings **Yesterday**, **Today** and **Blockers**.
- Step 8: the notes still carry those headings.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the default row holds the chosen template, the template page lists the built-in templates, applying one changes the notes to its headings and the next run keeps them
- FAIL when the built-in list is missing, a chosen template does not change the menu entry or the notes, or the notes fall back to the earlier headings

### Failure Triage

1. Check that the meeting is finished and not still processing.
2. Press Command-T again and choose the same template once more.
3. Check that a ChatGPT account is signed in and that the summary entry does not start with **Configure**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no ChatGPT account is signed in.
- Undo: set the **Default template** row back to the name noted in step 2, then press Command-T on the meeting, choose **Auto** and apply it the same way with Command-R.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`summaries-and-templates/meeting-templates.md`](../../feature-catalog/summaries-and-templates/meeting-templates.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Summaries and templates
- Playbook ID: MUE-104
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `summaries-and-templates/meeting-templates.md`
