---
title: "MUE-200 -- Sample history"
description: "This scenario checks Sample history for MUE-200: a fixed interval samples the selected source and refuses an unknown source name or a timestamp without a zone."
version: 1.0.0.0
---

# MUE-200 -- Sample history

---

## 1. OVERVIEW

This scenario checks that a chosen interval returns a bounded sample of the source the caller selects and that an empty source list returns screen history alone.
It also checks the two refusals a caller meets first, an unknown source name and a timestamp without a timezone.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is open and dictation works in this install, with a local dictation model downloaded.
- Muesli holds the Microphone, Accessibility and Input Monitoring permissions.
- Note the day of your dictation. In every command below, replace `2026-02-01` with the day before it and `2026-02-04` with the day after it.

- Feature ID: MUE-200
- Feature Name: Sample history
- Scenario Objective: A dictation falls inside the sampled interval and is returned when its source is selected, while an unknown source and a timestamp without a zone are refused.
- Exact Prompt: `I want to pull a bounded sample of my own saved history for a time range and see which source names the command accepts.`

### Exact Command Sequence

1. Start a dictation and say `We keep the frames and drop the painted glass.` then stop.
2. Click **Dictations** in the sidebar and check the newest row.
3. Run `muesli-cli history sample --from 2026-02-01T00:00:00Z --until 2026-02-04T00:00:00Z`.
4. Run `muesli-cli history sample --from 2026-02-01T00:00:00Z --until 2026-02-04T00:00:00Z --sources dictations`.
5. Run `muesli-cli history sample --from 2026-02-01T00:00:00Z --until 2026-02-04T00:00:00Z --sources podcasts` with that source name as written.
6. Run `muesli-cli history sample --from 2026-02-01T00:00:00 --until 2026-02-04T00:00:00Z --sources dictations` with the first timestamp left without a zone.

### Expected Signals

- Step 2: the newest row shows the sentence you dictated.
- Step 3: the JSON shows `ok` as `true` and `history` holds no dictation entry, since screen history is the only default source. The list is empty unless Time Turner captured something in that range. The output also has a `coverage` line that begins with `Partial samples`.
- Step 4: `history` holds one entry with a `kind` of `dictations` and a `text` that repeats the sentence you dictated.
- Step 5: the command exits with status 4 and an error code of `invalid_input` with the message `Unknown history source: podcasts`.
- Step 6: the command exits with status 4 and an error code of `invalid_input` with the message `Timestamp must include a timezone.`

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the interval returns the dictated sentence when the dictations source is selected. Both a bad source name and a timestamp without a zone are refused.
- FAIL when the selected source returns no entry for a dictation inside the interval or an unknown source name is accepted or a timestamp without a zone is accepted

### Failure Triage

1. Move the two dates one day out on each side and run step 4 again, because a timezone can shift a recording out of a narrow window.
2. Run `muesli-cli dictations list --limit 1` and check that the `timestamp` of the newest dictation falls inside your interval.
3. Run `muesli-cli history read dictations <id>` with the id from that list to check the record itself.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example dictation is not set up, so there is no saved source to sample.
- Undo: Hover the dictation row in **Dictations** and click the button whose help text reads **Delete dictation**, then confirm **Delete** in the **Delete Dictation** alert.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/history-sample.md`](../../feature-catalog/command-line/history-sample.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-200
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/history-sample.md`
