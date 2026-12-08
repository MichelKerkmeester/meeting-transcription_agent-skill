---
title: "MUE-135 -- Cleanup prompts manager"
description: "This scenario checks Cleanup prompts manager for MUE-135: a duplicated cleanup preset is renamed, made active, read in the settings row and deleted again."
version: 1.0.0.0
---

# MUE-135 -- Cleanup prompts manager

---

## 1. OVERVIEW

This scenario duplicates the built-in cleanup preset, gives it a name and its own instructions and then deletes it. It checks the manager and the settings row that carries the chosen preset. The preset text is what a configurable cleanup model receives.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- **AI transcript cleanup** is on.
- **Cleanup source** is **Local Model** and **Cleanup model** is **Qwen Basic Cleanup**.
- No cleanup preset is named `Lantern cleanup`.

- Feature ID: MUE-135
- Feature Name: Cleanup prompts manager
- Scenario Objective: A duplicated preset becomes the active **Cleanup preset**, shows its text in the settings preview and is removed without touching the built-in preset.
- Exact Prompt: `I want to keep my own cleanup instructions as a preset I can pick and remove later.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, choose **Dictations** and find **Dictation Cleanup**. Note the **Cleanup preset** value.
2. Click **Manage Presets…** and read the sheet title.
3. Under **Built-in Presets**, click **Duplicate** on **Default Cleanup**.
4. In **Name**, replace the text with `Lantern cleanup`. In **Prompt**, replace the text with `Keep Velmoor and Kestrelite exactly as spoken.` Then click **Create preset**.
5. Check the new row under **Custom Presets** and click **Done**.
6. Read the **Cleanup preset** row and the prompt preview under it.
7. Click **Manage Presets…**, click **Delete** on `Lantern cleanup` and confirm with **Delete**.

### Expected Signals

- Step 2: the sheet is titled **Manage Cleanup Presets** and offers **New preset** and **Done**.
- Step 3: an editor opens with **Name** and **Prompt** already filled.
- Step 4: `Lantern cleanup` appears under **Custom Presets** with **Active**.
- Step 6: the **Cleanup preset** row reads `Lantern cleanup` and the preview shows the typed instruction.
- Step 7: the row is gone, **Default Cleanup** is marked **Active** and the preview returns to the default text.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the duplicated preset is renamed, marked **Active**, shown in the **Cleanup preset** row and deleted again.
- FAIL when the editor refuses the valid name or prompt, the new preset is not marked **Active**, the settings row keeps the old preset or the deleted preset stays in the list.

### Failure Triage

1. Check that **Cleanup model** still reads **Qwen Basic Cleanup**, because a trained model replaces the manager with **Built in**.
2. Check that the typed name has no leading or trailing space and does not repeat **Default Cleanup**.
3. Close and reopen the sheet to see whether the preset was saved.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no configurable cleanup model is downloaded.
- Undo: If `Lantern cleanup` still exists, delete it in **Manage Presets…**. Choose the preset you noted in step 1 from the **Cleanup preset** menu.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcript-cleanup/cleanup-prompts.md`](../../feature-catalog/transcript-cleanup/cleanup-prompts.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcript cleanup
- Playbook ID: MUE-135
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcript-cleanup/cleanup-prompts.md`
