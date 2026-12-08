---
title: "MUE-192 -- Get a dictation"
description: "This scenario checks Get a dictation for MUE-192: the command returns one dictation with its stored text, and an unknown id fails cleanly"
version: 1.0.0.0
---

# MUE-192 -- Get a dictation

---

## 1. OVERVIEW

This scenario checks that the get command returns one dictation with its stored text and that an unknown id fails instead of returning another record. It matters because a caller reads the transcript only after it has picked the right row.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- Microphone access is granted to Muesli and a dictation model is ready, so a short dictation transcribes.
- A dictation shortcut is set in the **Dictation** section of **Shortcuts** and a short sentence transcribes when you speak into it.
- The muesli-cli tool you run comes from the same install as the app you are testing.

- Feature ID: MUE-192
- Feature Name: Get a dictation
- Scenario Objective: The newest dictation comes back with its stored text and its list fields, and an unknown id returns a not-found error.
- Exact Prompt: `I want to read the full text of one of my dictations by its id.`

### Exact Command Sequence

1. Open TextEdit and click in a new document so it is the frontmost app.
2. Press your dictation shortcut and say `The Velmoor lanterns use Kestrelite frames.` then stop the dictation.
3. Open Muesli, click **Dictations** in the sidebar and find the new row under **TODAY**.
4. Run `muesli-cli dictations list --limit 1` and note the `id` of the only row.
5. Run `muesli-cli dictations get <id>` with the `id` from step 4.
6. Run `muesli-cli dictations get 0`.

### Expected Signals

- Step 3: a new row holding the sentence sits at the top of the **TODAY** group.
- Step 5: exit status 0 and `data.rawText` holds the words you spoke.
- Step 6: exit status 3 and `error.code` reads `not_found`.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the record carries `rawText` with the words you spoke, the same `id`, `timestamp`, `wordCount` and `appContext` as the list row, and the unknown id fails with `not_found`.
- FAIL when `rawText` is empty or belongs to another dictation, or when the unknown id returns a record or a success status.

### Failure Triage

1. Check that the `id` from step 4 belongs to the row at the top of the **Dictations** page.
2. Run `muesli-cli dictations list --limit 3` and compare the top `id` with the one you used.
3. Run `muesli-cli info` and check that the support directory belongs to the app you are testing.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example dictation is not set up on this Mac.
- Undo: on the new row click the button whose help text reads **Delete dictation** and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/dictations-get.md`](../../feature-catalog/command-line/dictations-get.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-192
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictations-get.md`
