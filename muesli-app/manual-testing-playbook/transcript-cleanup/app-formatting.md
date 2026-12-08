---
title: "MUE-139 -- Per-app dictation formatting"
description: "This scenario checks Per-app dictation formatting for MUE-139: a dictated pronoun loses its capital in an app with a formatting rule and keeps it in an app without one."
version: 1.0.0.0
---

# MUE-139 -- Per-app dictation formatting

---

## 1. OVERVIEW

This scenario uses a TextEdit rule that follows **Lowercase chat** and dictates the same sentence into TextEdit and Notes. The sentence starts with the pronoun I, so the lowercase rule is easy to see. This checks that the receiving app decides the formatting, not a global style.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- Muesli has Microphone and Accessibility access.
- No formatting rule exists for TextEdit. Add one for this scenario with **Add App…** and the **Template** menu, choosing **Lowercase chat**.
- No formatting rule exists for Notes.
- **AI transcript cleanup** is off, so the recognizer and the rule alone shape the text.
- The words you dictate come from the fixture script.
- You know your dictation shortcut. The **Dictation** section of **Shortcuts** shows **Hold to record, release to transcribe**.

- Feature ID: MUE-139
- Feature Name: Per-app dictation formatting
- Scenario Objective: The TextEdit insertion starts with a lowercase `i` and no final period, while the Notes insertion keeps the capital `I`.
- Exact Prompt: `I want one app to write my dictation in lowercase and leave the other apps alone.`

### Exact Command Sequence

1. Click **Settings**, choose **Dictations** and find **App Formatting**. Check that the TextEdit row shows **Lowercase chat**.
2. Open TextEdit, click in a new document and dictate `I will redraw the walking map tomorrow`.
3. Read the inserted sentence.
4. Open Notes, click in a new note and dictate the same sentence.
5. Read the inserted sentence.
6. Click **Dictations** in the sidebar and compare the two newest rows.

### Expected Signals

- Step 3: the insertion starts with `i will redraw the walking map` and ends without a period.
- Step 5: the insertion starts with `I will redraw the walking map`.
- Step 6: the newest rows repeat those two forms.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the TextEdit insertion starts with a lowercase `i`, ends without a period and the Notes insertion keeps the capital `I`.
- FAIL when the TextEdit insertion keeps the capital `I` or a final period. FAIL also when the Notes insertion starts with a lowercase `i`.

### Failure Triage

1. Check that the TextEdit row in **App Formatting** still reads **Lowercase chat**.
2. Dictate `I` alone and check whether it lands as `i` in TextEdit and `I` in Notes.
3. Check the two newest rows in **Dictations** and compare their first letters.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example Accessibility access is missing, so the paste does not land.
- Undo: In **App Formatting**, open the TextEdit row and click **Remove App**. Delete the two new dictations in **Dictations**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcript-cleanup/app-formatting.md`](../../feature-catalog/transcript-cleanup/app-formatting.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcript cleanup
- Playbook ID: MUE-139
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcript-cleanup/app-formatting.md`
