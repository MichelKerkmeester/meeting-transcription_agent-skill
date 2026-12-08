---
title: "MUE-194 -- Get a screen capture"
description: "This scenario checks Get a screen capture for MUE-194: one capture comes back with its text, and an output path writes a new PNG of that moment"
version: 1.0.0.0
---

# MUE-194 -- Get a screen capture

---

## 1. OVERVIEW

This scenario checks that the get command reads one capture with its text and that an output path writes the image of that moment as a new PNG. It matters because a vision-capable caller needs the still of the moment a search found.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Screen Recording and Accessibility are granted to Muesli.
- **Time Turner** is on in **Settings** → **Experimental**.
- A capture of a window that held the word `lantern` is in today's screen history and its screenshot has not expired.
- No file named `lantern-capture.png` is on the Desktop.
- The muesli-cli tool you run comes from the same install as the app you are testing.

- Feature ID: MUE-194
- Feature Name: Get a screen capture
- Scenario Objective: One capture returns its text without an export, then with an output path writes a PNG and refuses a second write to the same file.
- Exact Prompt: `I want to read one screen capture and save its picture as a file I can look at.`

### Exact Command Sequence

1. Run `muesli-cli time-turner search --query lantern --limit 3` and note the `id` of the first row.
2. Run `muesli-cli time-turner get <id>` with the `id` from step 1.
3. Run `muesli-cli time-turner get <id> --output ~/Desktop/lantern-capture.png` with the same `id`.
4. Open `lantern-capture.png` from the Desktop in Preview.
5. Run `muesli-cli time-turner get <id> --output ~/Desktop/lantern-capture.png` with the same `id`.

### Expected Signals

- Step 1: exit status 0 and the first row reports `mediaExists` true.
- Step 2: exit status 0 with `lantern` in `data.ocrText` and no `screenshotPath` value in `data`.
- Step 3: exit status 0 and `data.screenshotPath` holds the path you passed.
- Step 4: the picture shows the window content named in `ocrText`.
- Step 5: exit status 4 and `error.message` says the output already exists.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the capture text comes back, the call with an output path writes the PNG and reports its path, the picture matches the capture, and the repeated export is refused.
- FAIL when the export writes no file, when `screenshotPath` stays empty after `--output`, or when a second export replaces the existing file.

### Failure Triage

1. Check that step 1 returned a row with `mediaExists` true and not a row whose screenshot has expired.
2. Check that the Desktop holds no earlier file with the same name.
3. Run `muesli-cli info` and check that the support directory belongs to the app you are testing.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no capture holds the search word and its screenshot has expired.
- Undo: delete `lantern-capture.png` from the Desktop. If you turned **Time Turner** on only for this run, turn it off again in **Settings** → **Experimental**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/time-turner-get.md`](../../feature-catalog/command-line/time-turner-get.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-194
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/time-turner-get.md`
