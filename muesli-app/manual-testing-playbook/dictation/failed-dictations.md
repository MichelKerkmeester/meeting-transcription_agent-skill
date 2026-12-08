---
title: "MUE-016 -- Failed dictation recovery"
description: "This scenario checks Failed dictation recovery for MUE-016: a failed hosted take is kept, listed above the history and discarded again."
version: 1.0.0.0
---

# MUE-016 -- Failed dictation recovery

---

## 1. OVERVIEW

This scenario checks that a dictation whose transcription fails is kept on this Mac and listed under **Recordings to recover** above the history. The list appears only after a real failure, so the run creates one by taking the network away while no local fallback model is installed. A retry that succeeds needs a downloaded local model and stays out of this run.

---

## 2. SCENARIO CONTRACT

Needs: recording, network-backend, api-key, permission

Preconditions:
- Muesli is installed and open.
- The **Provider** row in the **Dictations** pane of **Settings** is set to **OpenRouter** with a connected paid key and a transcription model chosen.
- The Mac runs a macOS version before 26, so the model row under **Provider** reads **No compatible model installed**. From macOS 26 Apple Speech counts as installed and is used as the fallback, so record `SKIP` there.
- Microphone is granted to muesli in System Settings.
- The **Privacy** switch on the **Timeline** page is off.
- Wi-Fi is on when you start.

- Feature ID: MUE-016
- Feature Name: Failed dictation recovery
- Scenario Objective: A hosted take that fails without a local fallback is listed under **Recordings to recover** and removed again by **Discard recording**.
- Exact Prompt: `I want a failed dictation kept so I can retry it or throw the recording away.`

### Exact Command Sequence

1. Click in an empty TextEdit document.
2. Switch Wi-Fi off from the menu bar of macOS.
3. Start a dictation with your dictation shortcut, read aloud the first fixture line about the planning check-in, then stop it.
4. Wait for the alert, then click **Later**.
5. Switch Wi-Fi back on.
6. Open **Dictations** in the sidebar and look above the history list.
7. Click the date button of the row in that section.
8. Click **Discard**, then **Discard recording**.

### Expected Signals

- Step 3: no text appears in TextEdit.
- Step 4: an alert titled **Dictation failed. Your recording is saved.** shows the buttons **Later**, **Retry locally** and **Show Recording**.
- Step 6: the section **Recordings to recover** sits above the list with one row dated today.
- Step 7: the row opens and shows a message, an audio player and the button **Show recording in Finder**.
- Step 8: a dialog titled **Discard this failed recording?** appears and, after **Discard recording**, the section leaves the page.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the failed take is kept, listed under **Recordings to recover** and removed by **Discard recording**.
- FAIL when the failed take is lost with no row under **Recordings to recover** or the row survives **Discard recording**.

### Failure Triage

1. Reopen **Dictations** so the recovery list loads again.
2. Check the **Privacy** switch on the **Timeline** page is off, because a temporary session keeps no recovery copy.
3. Repeat once with Wi-Fi switched off before the dictation starts.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a compatible local model is installed so the take falls back instead of failing.
- Undo: set **Provider** back to its earlier value if you changed it for the setup. No recovery row is left once the recording is discarded.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`dictation/failed-dictations.md`](../../feature-catalog/dictation/failed-dictations.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Dictation
- Playbook ID: MUE-016
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `dictation/failed-dictations.md`
