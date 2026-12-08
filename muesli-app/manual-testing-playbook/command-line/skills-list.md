---
title: "MUE-202 -- List skills"
description: "This scenario checks List skills for MUE-202: the built-in history tasks and the meeting templates are listed with the ids that the skill read command expects, including a template added in the app."
version: 1.0.0.0
---

# MUE-202 -- List skills

---

## 1. OVERVIEW

This scenario checks that the skill list names every built-in history task and every meeting template with a stable id and a summary.
It also checks that a template created in the app appears under a template id, which is how a caller finds the id to read next.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is open.
- No meeting template is named `Lantern Orchard`.

- Feature ID: MUE-202
- Feature Name: List skills
- Scenario Objective: The list holds the five built-in task ids, a row for the automatic template and a row for the template created in this run.
- Exact Prompt: `I want to see which history tasks and meeting templates I can read, including one I just added in the app.`

### Exact Command Sequence

1. Click **Settings** in the sidebar and click **Meetings**.
2. Find **Meeting Notes** and click **Manage Templates…**.
3. Click **New template**, type `Lantern Orchard` into **Name** and type `Summarise the lantern decisions and the open questions.` into **Prompt**.
4. Click **Create template**, then click **Done**.
5. Run `muesli-cli skills list`.

### Expected Signals

- Step 2: a window titled **Manage Templates** opens.
- Step 4: `Lantern Orchard` appears in the list of templates.
- Step 5: the JSON lists `daily-recap`, `resume-work`, `project-brief`, `follow-ups` and `find-meetings`, with `requiresQuery` set to `true` for `project-brief` only.
- Step 5: a row with an `id` of `template-auto` has a `title` of `Meeting summary` and a `summary` of `Meeting template`.
- Step 5: a row with a `title` of `Lantern Orchard` has a `summary` of `Custom` and an `id` that starts with `template-`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when every built-in task id is listed with its `requiresQuery` value and the template created in the app appears with an id that begins with `template-`
- FAIL when a built-in task id is missing or the new template is absent from the list or a template row has an id without the `template-` prefix

### Failure Triage

1. Open **Manage Templates…** again and check that `Lantern Orchard` is still there.
2. Quit and reopen Muesli, then run `muesli-cli skills list` again.
3. Check that the command reads the install you edited, since a dev lane needs `--support-dir`.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the template is not saved in the app that the command reads.
- Undo: Click **Settings** in the sidebar, click **Meetings**, open **Manage Templates…**, click **Delete** on `Lantern Orchard` and confirm the delete alert.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/skills-list.md`](../../feature-catalog/command-line/skills-list.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-202
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/skills-list.md`
