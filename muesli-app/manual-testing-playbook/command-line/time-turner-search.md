---
title: "MUE-193 -- Search screen history"
description: "This scenario checks Search screen history for MUE-193: a word from a screen capture is found by the command and by the app search"
version: 1.0.0.0
---

# MUE-193 -- Search screen history

---

## 1. OVERVIEW

This scenario checks that the search command finds a screen capture by a word in its text and returns it newest first as JSON. It matters because this search is how a caller locates an earlier moment without a model or an image export.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Screen Recording and Accessibility are granted to Muesli.
- **Time Turner** is on in **Settings** → **Experimental**.
- Screen history is not paused and the app in front is not excluded from capture.
- The muesli-cli tool you run comes from the same install as the app you are testing.

- Feature ID: MUE-193
- Feature Name: Search screen history
- Scenario Objective: A capture of a window holding the word lantern comes back as the first JSON row and also shows in the app search.
- Exact Prompt: `I want to find the moment a word was on my screen by searching the captured text.`

### Exact Command Sequence

1. Open TextEdit and type `lantern Kestrelite Velmoor` in a new document.
2. Leave the TextEdit window in front for about thirty seconds.
3. Open Muesli and click **Time Turner** in the sidebar.
4. In the **History** tab click the search button whose tooltip reads **Search by text, app, and date**, type `lantern` and read the matches.
5. Run `muesli-cli time-turner search --query lantern --limit 5`.

### Expected Signals

- Step 4: at least one match shows a thumbnail of the TextEdit window with `lantern` in the text under it.
- Step 5: exit status 0 and the first row of `data` holds `lantern` in its `ocrText`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the first row describes the capture you just made, its `ocrText` holds the search word, and the app search lists the same capture first.
- FAIL when the command returns no rows, when the first row is a different capture, or when the app search lists a capture the command does not return.

### Failure Triage

1. Run `muesli-cli time-turner search --limit 5` without `--query` and check whether the newest captures are returned at all.
2. In the **Time Turner** page check that the pause control's tooltip reads **Pause screen history**, which means capture is running.
3. Run `muesli-cli info` and check that the support directory belongs to the app you are testing.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Time Turner is off and cannot be turned on.
- Undo: if you turned **Time Turner** on only for this run, turn it off again in **Settings** → **Experimental**. Nothing else to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/time-turner-search.md`](../../feature-catalog/command-line/time-turner-search.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-193
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/time-turner-search.md`
