---
title: "MUE-018 -- Voice notes"
description: "This scenario checks Voice notes for MUE-018: the record button saves a note's transcript in the history instead of another app."
version: 1.0.0.0
---

# MUE-018 -- Voice notes

---

## 1. OVERVIEW

This scenario checks that the **Record Voice Note** button records a spoken note and saves its transcript in the dictations history. A voice note is not typed into the frontmost app, so the new history row is the proof.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- The Muesli setup chose voice notes, so **Dictations** shows **Record Voice Note**. Without that button record `SKIP`.
- Muesli is installed and open.
- The app was set up with an onboarding choice that includes voice notes, for example **Everything**.
- A local dictation model is downloaded from **Models**.
- Microphone is granted to muesli in System Settings.
- The **Privacy** switch on the **Timeline** page is off.

- Feature ID: MUE-018
- Feature Name: Voice notes
- Scenario Objective: The button records a note, reads **Stop Voice Note** while it runs and leaves one transcript row under **Today**.
- Exact Prompt: `I want to say a quick note out loud and have muesli keep the words for me.`

### Exact Command Sequence

1. Open **Dictations** in the sidebar.
2. Click **Record Voice Note**.
3. Read aloud the first fixture line about the planning check-in and the second one about the budget.
4. Click **Stop Voice Note**.
5. In Terminal run `muesli-cli dictations list --limit 1`.

### Expected Signals

- Step 2: the button changes to **Stop Voice Note**.
- Step 3: the button keeps reading **Stop Voice Note** while you speak.
- Step 4: the button returns to **Record Voice Note** and a new row appears under **Today** with the words you read.
- Step 5: exit status 0 and `data` holds one row with a `wordCount` above zero.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the note's transcript shows under **Today** and the command reports a saved row with words.
- FAIL when no row appears after **Stop Voice Note** or the button never returns to **Record Voice Note**.

### Failure Triage

1. Reopen **Dictations** so the list loads again.
2. Check the model row in **Settings** still names a downloaded model.
3. Check the **Privacy** switch on the **Timeline** page is off, because a temporary session keeps no history row.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the onboarding choice did not include voice notes and the button is absent.
- Undo: select the note in **Dictations**, press Control-X and confirm **Delete**.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/voice-notes.md`](../../feature-catalog/dictation/voice-notes.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-018
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/voice-notes.md`
