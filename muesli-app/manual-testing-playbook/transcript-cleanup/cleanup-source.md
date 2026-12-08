---
title: "MUE-136 -- Cleanup model source"
description: "This scenario checks Cleanup model source for MUE-136: the cleanup model in use is marked active in the Cleanup category and an update is offered only with a newer signed release."
version: 1.0.0.0
---

# MUE-136 -- Cleanup model source

---

## 1. OVERVIEW

This scenario checks the **Cleanup** category of the Models screen against the cleanup model in use. A newer build appears as an **Update** button only when the signed catalog lists one, a state a user cannot create from the app. The update prompt names the download size and the model it keeps running.

---

## 2. SCENARIO CONTRACT

Needs: model-download

Preconditions:
- Muesli is installed and open.
- A cleanup model is downloaded and selected. The **Cleanup model** row under **Dictation Cleanup** reads **muesli Cleanup Lite**.
- **AI transcript cleanup** is on.
- Muesli has network access, so it can read the cleanup model catalog.

- Feature ID: MUE-136
- Feature Name: Cleanup model source
- Scenario Objective: The selected cleanup model is marked **Cleanup Active** in the **Cleanup** category and any **Update** offer names the download size and the model it keeps running.
- Exact Prompt: `I want to see which cleanup model my dictations use and whether a newer build is waiting.`

### Exact Command Sequence

1. Click **Settings**, choose **Dictations** and read the **Cleanup model** value under **Dictation Cleanup**.
2. Click **Models** in the sidebar and choose **Cleanup** at the top.
3. Find the card with the same model name and read its badge.
4. If the card shows **Update**, click it and read the prompt. Then click **Cancel**.

### Expected Signals

- Step 1: **Cleanup model** reads **muesli Cleanup Lite**.
- Step 3: the matching card carries **Cleanup Active** and a size next to its name.
- Step 4: the prompt is titled with the model name and offers **Update** and **Cancel**. Its message names a download size and says **Cleanup keeps using the current model until the update finishes.**

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the selected model's card is marked **Cleanup Active** and, if an **Update** is offered, its prompt names a download size and keeps the current model until the update finishes.
- FAIL when the card marks another model active, an **Update** button starts a download without a prompt or the prompt names no download size.

### Failure Triage

1. Check that **Cleanup source** is **Local Model**, because a hosted source has no card in **Cleanup**.
2. Quit and reopen Muesli, then revisit **Models** so the catalog check runs again.
3. Compare the card badge with the **Cleanup model** row in Settings.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no cleanup model is downloaded. A missing **Update** button is normal and not a blocker.
- Undo: Nothing to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcript-cleanup/cleanup-source.md`](../../feature-catalog/transcript-cleanup/cleanup-source.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcript cleanup
- Playbook ID: MUE-136
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcript-cleanup/cleanup-source.md`
