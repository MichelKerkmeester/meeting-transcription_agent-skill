---
title: "MUE-196 -- List Vidshot captures"
description: "This scenario checks List Vidshot captures for MUE-196: the newest Vidshot captures come back with their state, length and title"
version: 1.0.0.0
---

# MUE-196 -- List Vidshot captures

---

## 1. OVERVIEW

This scenario checks that the list command returns the recent Vidshot captures with the fields a caller needs to pick one. It matters because every other captures command starts from an id that this list prints.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Screen Recording, Microphone, Accessibility and Input Monitoring are granted to Muesli.
- **Vidshot** is on in **Settings** → **Experimental**.
- The muesli-cli tool you run comes from the same install as the app you are testing.

- Feature ID: MUE-196
- Feature Name: List Vidshot captures
- Scenario Objective: A capture made for this run is the first row, with its state, length, title and bundle path.
- Exact Prompt: `I want to see my recent Vidshot recordings listed with their state and title.`

### Exact Command Sequence

1. Open TextEdit and type `lantern Kestrelite` in a new document.
2. Open the muesli menu in the menu bar and click **Start Vidshot**.
3. Drag a box around the TextEdit window.
4. Say `The Velmoor lanterns use Kestrelite frames.` while the capture records.
5. Click **Finish** in the recording pill and wait for the capture to be prepared.
6. Click **Vidshots** in the sidebar and note the title and the length of the newest capture.
7. Run `muesli-cli captures list --limit 5`.

### Expected Signals

- Step 5: a notification titled **Vidshot ready** appears, or the pill offers **Open**.
- Step 6: the **Vidshots** page shows the new capture with its title and a length in minutes and seconds.
- Step 7: exit status 0 and the first row of `data` carries `id`, `createdAtMs`, `durationMs`, `state`, `title` and `bundlePath`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the first row describes the capture you just made, its `state` reads `ready`, and its `title` matches the title on the **Vidshots** page.
- FAIL when the command fails, when the capture you just made is missing from the rows, or when the title or the state differs from the page.

### Failure Triage

1. Open the muesli menu in the menu bar and check that it shows **Finish Vidshot** or **Start Vidshot**, which means the Vidshot setting is on.
2. Run `muesli-cli captures list --limit 1` and check whether any row comes back.
3. Run `muesli-cli info` and check that the support directory belongs to the app you are testing.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Vidshot is off or one of its four permissions is denied.
- Undo: on the **Vidshots** page click the delete action and confirm **Delete capture**. If you turned **Vidshot** on only for this run, turn it off again in **Settings** → **Experimental**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/captures-list.md`](../../feature-catalog/command-line/captures-list.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-196
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/captures-list.md`
