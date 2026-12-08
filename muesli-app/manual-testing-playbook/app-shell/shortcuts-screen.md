---
title: "MUE-216 -- Shortcuts screen"
description: "This scenario checks Shortcuts screen for MUE-216: each feature card shows its saved key, Change records the next key press and Escape keeps the key that was already saved."
version: 1.0.0.0
---

# MUE-216 -- Shortcuts screen

---

## 1. OVERVIEW

This scenario checks the **Shortcuts** page: one card per feature, the key badge, the **Change…** button that takes the next key press and the cancel path that must keep the saved key. It matters because a capture that goes wrong rewrites a global key for every app on the Mac, and the only way back is another capture.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open, and setup is finished.
- Push to Talk is on for this copy, which the **Dictation** choice during setup sets, so the **Dictation** card shows a key to change.
- No dictation and no meeting recording is running.
- Note the key on the **Dictation** card before step 3, so that Undo can put it back.

- Feature ID: MUE-216
- Feature Name: Shortcuts screen
- Scenario Objective: Escape during a capture keeps the saved dictation key and a captured chord replaces it on the card.
- Exact Prompt: `I want to give dictation a different key and see what happens when I change my mind halfway.`

### Exact Command Sequence

1. Click **Shortcuts** in the sidebar.
2. Note the key on the badge of the **Dictation** card.
3. Click **Change…** on that card.
4. Press Escape.
5. Click **Change…** again and then press and release Control-Option-J.
6. Wait a few seconds and then read the badge again.

### Expected Signals

- Step 1: the page title **Shortcuts** with the line **Choose your preferred shortcuts for dictation and computer use commands.**, and the cards **Dictation**, **Computer Use Command**, **Vidshot**, **Quill**, **Meeting Recording** and **Hands-Free Mode**.
- Step 2: the **Dictation** card shows a key badge and a **Change…** button beside it.
- Step 3: the button text changes from **Change…** to **Press shortcut…**.
- Step 4: the button reads **Change…** again and the badge still shows the key from step 2.
- Step 5: the badge switches to the new chord, and the button shows **Saving…** for as long as the save takes.
- Step 6: the button reads **Change…** again and the badge still shows the new chord.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the badge takes the captured chord and Escape leaves the key from step 2 in place.
- FAIL when the badge keeps the old key after a captured chord, Escape replaces the saved key, or the card gives no prompt while a capture runs.

### Failure Triage

1. Read any warning line beside the card, because a chord macOS already owns is refused with a message instead of being saved.
2. Press Escape once in case a capture is still running, then click **Change…** again.
3. Check that no dictation and no meeting is running, because a change is refused while the app is busy.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a dictation or a meeting is running, so a key capture is refused.
- Undo: click **Change…** on the **Dictation** card and press the key noted in step 2 again. If that key was a single modifier, press and release that modifier alone.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/shortcuts-screen.md`](../../feature-catalog/app-shell/shortcuts-screen.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-216
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/shortcuts-screen.md`
