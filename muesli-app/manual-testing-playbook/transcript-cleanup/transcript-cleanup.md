---
title: "MUE-133 -- AI transcript cleanup"
description: "This scenario checks AI transcript cleanup for MUE-133: a dictation that corrects itself out loud is replaced by the cleaned reply once the switch is on."
version: 1.0.0.0
---

# MUE-133 -- AI transcript cleanup

---

## 1. OVERVIEW

This scenario turns on **AI transcript cleanup** with an on-device model and dictates a sentence that corrects itself out loud. With the switch on, the inserted text should drop the spoken correction. This is the main path to clean dictation without hand edits.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is installed and open.
- Muesli has Microphone and Accessibility access.
- The **muesli Cleanup Lite** model is downloaded and its card in **Models** under **Cleanup** shows **Cleanup Active**.
- **AI transcript cleanup** is off.
- The words you dictate come from the fixture script.
- You know your dictation shortcut. The **Dictation** section of **Shortcuts** shows **Hold to record, release to transcribe**.

- Feature ID: MUE-133
- Feature Name: AI transcript cleanup
- Scenario Objective: A dictation with a spoken correction is inserted as a cleaned sentence without that correction once **AI transcript cleanup** is on.
- Exact Prompt: `I want the words I dictate to come out clean, without the correction I say out loud.`

### Exact Command Sequence

1. Click **Settings** in the sidebar and choose **Dictations** at the top.
2. Under **Dictation Cleanup**, check that **AI transcript cleanup** is off and that no other row appears in the section.
3. Open TextEdit, click in a new document and hold the dictation shortcut. Say `We keep the Kestrelite frames, scratch that, we drop the painted glass` and release.
4. Read the inserted words in TextEdit.
5. Return to Muesli. Turn **AI transcript cleanup** on and read the rows that appear.
6. Return to TextEdit, click at the end of the first insertion and dictate the same sentence again.
7. Compare the second insertion with the first.

### Expected Signals

- Step 2: **Dictation Cleanup** holds only the **AI transcript cleanup** row and its switch is off.
- Step 4: the first insertion contains `scratch that` and both choices.
- Step 5: the section adds **Cleanup prompt** with **Built in**, a **Cleanup source** row that reads **Local Model** and a **Cleanup model** row that reads **muesli Cleanup Lite**.
- Step 6: the second insertion contains `drop the painted glass` and no `scratch that`.
- Step 7: the second insertion no longer carries the dropped choice.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the switch stays on and the second insertion drops `scratch that` and the dropped choice.
- FAIL when the switch clears itself, the second insertion still contains `scratch that` or it keeps both choices.

### Failure Triage

1. Check that **Cleanup model** still reads **muesli Cleanup Lite** and that its card shows **Cleanup Active**.
2. Dictate one short sentence and check that the insertion is not empty.
3. Open **Dictations** and compare the newest row with the TextEdit insertion.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no on-device cleanup model is downloaded.
- Undo: Turn **AI transcript cleanup** off. In **Dictations**, hover each new row, click the trash button and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcript-cleanup/transcript-cleanup.md`](../../feature-catalog/transcript-cleanup/transcript-cleanup.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcript cleanup
- Playbook ID: MUE-133
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcript-cleanup/transcript-cleanup.md`
