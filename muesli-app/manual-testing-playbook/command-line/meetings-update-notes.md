---
title: "MUE-190 -- Update meeting notes"
description: "This scenario checks Update meeting notes for MUE-190: the command replaces the notes of one meeting and the app shows the new body"
version: 1.0.0.0
---

# MUE-190 -- Update meeting notes

---

## 1. OVERVIEW

This scenario checks that the update-notes command replaces the stored notes of one meeting and that the app then shows that body. It matters because a script can rewrite a summary while the transcript and the manual notes stay as they were.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is installed and open.
- The fixture script was recorded through the app, or a fixture recording from an earlier run is in the library, and that meeting is the most recent meeting and its recording has finished. Its **Notes** view shows generated notes, not the raw transcript, since a meeting without generated notes keeps showing its transcript after this command.
- The muesli-cli tool you run comes from the same install as the app you are testing.
- No file named `lantern-notes.md` is on the Desktop.

- Feature ID: MUE-190
- Feature Name: Update meeting notes
- Scenario Objective: The notes body passed on the command line shows in the app and in the command output, while the transcript and the manual notes stay as they were.
- Exact Prompt: `I want to replace the notes of one meeting from a text file and then see the new notes in the app.`

### Exact Command Sequence

1. In Muesli click **Meetings** in the sidebar and open the fixture meeting at the top of the list.
2. Click **Notes** in the document switcher and note the text the view shows.
3. Open TextEdit and press `Shift-Command-T` so the document is plain text.
4. Type `We keep the Kestrelite frames and drop the painted glass.` and save the document on the Desktop as `lantern-notes.md`.
5. Run `muesli-cli meetings list --limit 1` and note the `id` of the only row.
6. Run `muesli-cli meetings update-notes <id> --file ~/Desktop/lantern-notes.md` with the `id` from step 5.
7. Run `muesli-cli meetings get <id>` with the same `id`.
8. In Muesli open the same meeting from **Meetings** again and click **Notes**.

### Expected Signals

- Step 2: the **Notes** view shows the transcript of the fixture meeting or the summary it already had.
- Step 6: exit status 0 and `data.formattedNotes` holds the sentence you saved.
- Step 7: `data.rawTranscript` still holds the spoken transcript and `data.manualNotes` is unchanged.
- Step 8: the **Notes** view shows `We keep the Kestrelite frames and drop the painted glass.` and no transcript.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the command reports success with the new body in `formattedNotes`, the same body shows under **Notes**, and the transcript and the manual notes are unchanged.
- FAIL when the command fails, when the **Notes** view still shows the text from step 2, or when the transcript or the manual notes changed.

### Failure Triage

1. Check that the Desktop file is named exactly `lantern-notes.md` and holds the sentence you typed.
2. Run `muesli-cli info` and check that the support directory belongs to the app you are testing.
3. Run `muesli-cli meetings get <id>` and check whether `formattedNotes` in the output holds the new body.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no fixture meeting was recorded and none exists.
- Undo: delete `lantern-notes.md` from the Desktop. Delete the fixture meeting from **Meetings** when your run is over and confirm the alert titled **Delete Meeting**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`command-line/meetings-update-notes.md`](../../feature-catalog/command-line/meetings-update-notes.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Command line
- Playbook ID: MUE-190
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `command-line/meetings-update-notes.md`
