---
title: "MUE-178 -- Post-meeting hook"
description: "This scenario checks Post-meeting hook for MUE-178: a completed meeting runs the chosen hook with a payload that names the meeting, its start and its duration."
version: 1.0.0.0
---

# MUE-178 -- Post-meeting hook

---

## 1. OVERVIEW

This scenario checks that the post-meeting hook runs the chosen executable once a meeting completes and hands it a JSON payload on standard input. It also checks that the payload carries the meeting title and duration that this fork added. The app's own record of the exit status and of the older record file cannot be seen from the app, so this scenario checks the payload only.

---

## 2. SCENARIO CONTRACT

Needs: recording, model-download, permission

Preconditions:
- Muesli is open.
- Muesli has Microphone access in System Settings.
- A transcription model is downloaded.
- **Enable post-meeting hook** is off and the **Hook script** row reads **Choose a script…**.

- Feature ID: MUE-178
- Feature Name: Post-meeting hook
- Scenario Objective: A completed meeting runs the chosen hook and the payload it receives carries the meeting title and its recording details.
- Exact Prompt: `I want a script of my own to run after each meeting and to receive the meeting details, so I can check what it is given.`

### Exact Command Sequence

1. Open TextEdit, type `hook test` and press Command-C so the clipboard holds that text.
2. Open Muesli and click **Settings** in the sidebar.
3. Choose **Meetings** at the top of Settings and scroll to **Advanced**.
4. Turn on **Enable post-meeting hook**.
5. Click the folder button whose help text reads **Choose hook script**.
6. In the panel titled **Choose a hook script**, press Shift-Command-G, type `/usr/bin/pbcopy`, press Return and click **Choose Script**.
7. Open the muesli icon in the menu bar and choose **Start Meeting Recording**.
8. Say two lines of the fixture script and click **Stop** in the meeting window.
9. When the meeting is finished, open a new document in TextEdit and press Command-V.

### Expected Signals

- Step 4: the **Enable post-meeting hook** switch turns on and the **Hook script** row below it still reads **Choose a script…**.
- Step 6: the **Hook script** row shows `/usr/bin/pbcopy` in place of **Choose a script…**.
- Step 7: the meeting window shows a running duration and a **Stop** button.
- Step 9: the new document holds one line of JSON with `schemaVersion`, `event` set to `meeting.completed` and a `title` that names the meeting.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the pasted payload names the finished meeting with a title and a duration, so the hook ran and received the meeting details.
- FAIL when the clipboard still holds `hook test` or the pasted payload has no title and no duration for the meeting.

### Failure Triage

1. Check that **Enable post-meeting hook** is still on, because the hook runs only while the switch is on.
2. Check that the **Hook script** row names a file and not a folder, because the app runs the file itself and not a shell.
3. Check that the meeting reached its finished notes before you paste, because the hook runs after the meeting is stored.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the script file cannot be chosen in the panel.
- Undo: turn off **Enable post-meeting hook**, click the x whose help text reads **Clear hook script** and delete the fixture recording. The clipboard keeps the payload.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`export-and-hooks/meeting-hook.md`](../../feature-catalog/export-and-hooks/meeting-hook.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Export and hooks
- Playbook ID: MUE-178
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `export-and-hooks/meeting-hook.md`
