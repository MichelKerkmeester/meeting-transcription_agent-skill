---
title: "MUE-195 -- Read screen history"
description: "This scenario checks Read screen history for MUE-195: a fixed time range comes back oldest first with the range it used and a paging field"
version: 1.0.0.0
---

# MUE-195 -- Read screen history

---

## 1. OVERVIEW

This scenario checks that the history command reads a fixed time range and returns the observations oldest first with the bounds it used. It matters because a caller rebuilds what happened in order from these observations and must not read them backwards.

---

## 2. SCENARIO CONTRACT

Needs: permission

Preconditions:
- Muesli is installed and open.
- Screen Recording and Accessibility are granted to Muesli.
- **Time Turner** is on in **Settings** → **Experimental**.
- Today's screen history holds at least three captures from the last fifteen minutes.
- The muesli-cli tool you run comes from the same install as the app you are testing.

- Feature ID: MUE-195
- Feature Name: Read screen history
- Scenario Objective: The last fifteen minutes come back with observations in ascending time order inside the reported range and with a paging field.
- Exact Prompt: `I want to read what was on my screen in the last minutes in the order it happened.`

### Exact Command Sequence

1. Open TextEdit and keep its window in front for about a minute.
2. Switch back to Muesli and click **Time Turner** in the sidebar.
3. Open the **History** tab and check that today's moments are listed.
4. Run `muesli-cli time-turner history --last 15m`.
5. Run `muesli-cli time-turner history --last 15m --limit 2`.

### Expected Signals

- Step 3: the **History** tab shows moments for today from the last minutes.
- Step 4: exit status 0 and every `capturedAt` in `data.observations` is later than the one before it.
- Step 4: `data.from` and `data.until` bracket the moments you saw in the app.
- Step 5: exit status 0 with two observations in `data.observations` and `meta.hasMore` true while more moments fall in the range.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the observations come back oldest first inside the range reported in `from` and `until`, and `--limit 2` returns two rows with `hasMore` true while more remain.
- FAIL when the observations come back newest first, when an observation lies outside the range in `from` and `until`, or when `hasMore` is false while the app holds more moments in the range.

### Failure Triage

1. Run `muesli-cli time-turner history --last 1d --limit 5` and check whether any observation comes back at all.
2. In the **Time Turner** page check that the pause control's tooltip reads **Pause screen history**, which means capture is running.
3. Run `muesli-cli info` and check that the support directory belongs to the app you are testing.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example screen history holds no capture from the last fifteen minutes.
- Undo: if you turned **Time Turner** on only for this run, turn it off again in **Settings** → **Experimental**. Nothing else to undo.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/time-turner-history.md`](../../feature-catalog/command-line/time-turner-history.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-195
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/time-turner-history.md`
