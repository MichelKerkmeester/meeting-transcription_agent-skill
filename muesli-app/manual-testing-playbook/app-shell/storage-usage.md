---
title: "MUE-224 -- Local storage usage"
description: "This scenario checks Local storage usage for MUE-224: the Local storage section of Settings measures the app data and the downloaded models and gives each category its own row"
version: 1.0.0.0
---

# MUE-224 -- Local storage usage

---

## 1. OVERVIEW

This scenario checks that the Local storage section of Settings measures the app data and the downloaded models and gives each category its own row. The section is the only place a user can see what on disk belongs to the app, so a stalled total hides real usage.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and its dashboard window is open.
- At least one local model is downloaded from the Models page.

- Feature ID: MUE-224
- Feature Name: Local storage usage
- Scenario Objective: The Local storage section shows a total size, one row per category and a named list of the downloaded models.
- Exact Prompt: `I want to see how much disk space muesli and its downloaded models use.`

### Exact Command Sequence

1. Click **Settings** in the sidebar.
2. Choose **General** in the section picker at the top of the settings page.
3. Scroll down to the Local storage section and wait until the large size stops reading `Calculating…`.
4. Count the category rows that sit under the colored bar.
5. Click the **Downloaded models** row.
6. Click the refresh button whose help text reads **Refresh storage usage**.

### Expected Signals

- Step 1: the settings page opens with the section picker at the top.
- Step 2: the pane shows the Local storage section between the Permissions section and the Data section.
- Step 3: a size such as `2.4 GB` shows above the line **muesli data and downloaded models**, with a colored bar under it.
- Step 4: seven rows show, each with its own size. The line under them reads **Includes shared model caches**.
- Step 5: the row opens and lists each downloaded model by name with its size.
- Step 6: a small spinner shows beside the size and the numbers are measured again.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when a total size shows, all seven category rows carry a size and the model row opens into a named list
- FAIL when the total stays on `Calculating…` after a refresh, a category row is missing or the model row does not open while a model is on disk

### Failure Triage

1. Click the refresh button whose help text reads **Refresh storage usage** and wait ten seconds.
2. Quit and reopen muesli, then open the Local storage section again.
3. Open the Models page and check that one model shows as downloaded.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no local model is downloaded and the model row has nothing to list.
- Undo: Nothing to undo. The section only reads sizes.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/storage-usage.md`](../../feature-catalog/app-shell/storage-usage.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-224
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/storage-usage.md`
