---
title: "MUE-134 -- Filler word removal"
description: "This scenario checks Filler word removal for MUE-134: spoken fillers are removed from dictated text before it is inserted."
version: 1.0.0.0
---

# MUE-134 -- Filler word removal

---

## 1. OVERVIEW

This scenario dictates a sentence with several spoken fillers and checks the inserted text. Filler removal has no setting, so the only evidence is the difference between what you say and what appears. It matters because fillers make every dictation read badly.

---

## 2. SCENARIO CONTRACT

Needs: recording, permission

Preconditions:
- Muesli is installed and open.
- Muesli has Microphone and Accessibility access.
- **AI transcript cleanup** is off and no **App Formatting** rule exists for the app you dictate into, so only the recognizer and the filler filter shape the text.
- The words you dictate come from the fixture script.
- You know your dictation shortcut. The **Dictation** section of **Shortcuts** shows **Hold to record, release to transcribe**.

- Feature ID: MUE-134
- Feature Name: Filler word removal
- Scenario Objective: A dictated sentence with spoken fillers is inserted without `uh`, `um` or `hmm` and with a capital first letter.
- Exact Prompt: `I want to dictate a sentence with filler sounds and see them disappear from the text.`

### Exact Command Sequence

1. Click **Settings** in the sidebar, choose **Dictations** and check under **Dictation Cleanup** that **AI transcript cleanup** is off.
2. Open TextEdit and click in a new document.
3. Hold the dictation shortcut and say `uh, um, we keep the Kestrelite frames and we move the lanterns to the south path` then release.
4. Read the inserted sentence.
5. Click **Dictations** in the sidebar and read the newest row.

### Expected Signals

- Step 1: **AI transcript cleanup** is off and the section shows no other row.
- Step 4: the inserted sentence begins with `We` and holds no `uh`, `um` or `hmm`.
- Step 5: the newest row shows the same words as TextEdit.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the inserted sentence holds no `uh`, `um` or `hmm` and starts with a capital letter.
- FAIL when any of those fillers appears in the insertion or the sentence starts with a lowercase letter.

### Failure Triage

1. Speak the same sentence again more slowly and check whether the recognizer writes the fillers at all.
2. Check the newest row in **Dictations** to see which words reached the text.
3. Dictate `uh, um` alone and check that neither reaches the insertion.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example dictation is not set up on this Mac.
- Undo: Delete the new dictation from **Dictations**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`transcript-cleanup/filler-words.md`](../../feature-catalog/transcript-cleanup/filler-words.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Transcript cleanup
- Playbook ID: MUE-134
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `transcript-cleanup/filler-words.md`
