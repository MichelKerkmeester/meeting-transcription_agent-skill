---
title: "MUE-201 -- Read a history record"
description: "This scenario checks Read a history record for MUE-201: one dictation comes back as a current record with its text and its revision and a meeting read is refused."
version: 1.0.0.0
---

# MUE-201 -- Read a history record

---

## 1. OVERVIEW

This scenario checks that the command returns the current text of one saved dictation together with a revision that identifies it.
It also checks that meetings are refused by name, so a caller uses the meeting command instead of quoting a stale record.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is open and dictation works in this install, with a local dictation model downloaded.
- Muesli holds the Microphone, Accessibility and Input Monitoring permissions.

- Feature ID: MUE-201
- Feature Name: Read a history record
- Scenario Objective: A dictation record is read with its text and its revision while the same command refuses a meeting source.
- Exact Prompt: `I want to read back one of my dictations and check that the command will not hand me a meeting that way.`

### Exact Command Sequence

1. Start a dictation and say `We keep the frames and drop the painted glass.` then stop.
2. Click **Dictations** in the sidebar and check the newest row.
3. Run `muesli-cli dictations list --limit 1` and note the `id`.
4. Run `muesli-cli history read dictations <id>` with that id.
5. Run `muesli-cli history read meetings 1`.

### Expected Signals

- Step 3: the JSON shows the `id` of the newest dictation.
- Step 4: the JSON shows `ok` as `true`, a `kind` of `dictations`, a `text` that repeats the sentence, a `parentID` and a long `revision` value.
- Step 5: the command exits with status 4 and an error code of `invalid_input` with the message `Choose dictations, commands, quill, cotypist, chat or vidshots.`

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the dictation read returns its text with a revision and the meeting read is refused with status 4
- FAIL when the dictation read exits with a non-zero status or returns no text or a meeting read returns a meeting record

### Failure Triage

1. Run `muesli-cli dictations list --limit 3` and check that the id you used is the first row.
2. Run `muesli-cli history read dictations <id>` again with the id copied from that output.
3. Check that the dictation was saved in the install that the command reads, since a dev lane needs `--support-dir`.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no dictation is saved because dictation is not set up.
- Undo: Hover the dictation row in **Dictations** and click the button whose help text reads **Delete dictation**, then confirm **Delete** in the **Delete Dictation** alert.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/history-read.md`](../../feature-catalog/command-line/history-read.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-201
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/history-read.md`
