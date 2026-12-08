---
title: "MUE-191 -- List dictations"
description: "This scenario checks List dictations for MUE-191: the command returns recent dictations as rows with their time, length, word count and app"
version: 1.0.0.0
---

# MUE-191 -- List dictations

---

## 1. OVERVIEW

This scenario checks that the list command returns the recent dictations as JSON rows with their metadata and without the transcript text. It matters because these rows are the index a caller reads before it asks for one dictation by id.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- Microphone access is granted to Muesli and a dictation model is ready, so a short dictation transcribes.
- A dictation shortcut is set in the **Dictation** section of **Shortcuts** and a short sentence transcribes when you speak into it.
- No dictation with the sentence used in step 3 was made today.
- The muesli-cli tool you run comes from the same install as the app you are testing.

- Feature ID: MUE-191
- Feature Name: List dictations
- Scenario Objective: A dictation made for this run is the first row, with its time, length, word count and app context, and no transcript text.
- Exact Prompt: `I want to see my recent dictations as rows with their basic details and no transcript text.`

### Exact Command Sequence

1. Open Muesli and click **Dictations** in the sidebar.
2. Open TextEdit and click in a new document so it is the frontmost app.
3. Press your dictation shortcut and say `The Velmoor lanterns use Kestrelite frames.` then stop the dictation.
4. Click back in Muesli and find the new row under **TODAY**.
5. Run `muesli-cli dictations list --limit 5`.

### Expected Signals

- Step 3: the sentence appears in the TextEdit document.
- Step 4: a new row holding the sentence sits at the top of the **TODAY** group.
- Step 5: exit status 0 and the first row of `data` carries a `timestamp` from the last minute.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the first row carries `id`, `timestamp`, `durationSeconds`, `wordCount` and `appContext`, matches the dictation you just made, and no row carries the transcript text.
- FAIL when the command fails, when the dictation you just made is missing from the rows, or when a row carries the transcript text.

### Failure Triage

1. Click **Dictations** again and check that the row you dictated is still listed.
2. Run `muesli-cli info` and check that the support directory belongs to the app you are testing.
3. Dictate one more short sentence and run the command again.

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
| [`command-line/dictations-list.md`](../../feature-catalog/command-line/dictations-list.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-191
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/dictations-list.md`
