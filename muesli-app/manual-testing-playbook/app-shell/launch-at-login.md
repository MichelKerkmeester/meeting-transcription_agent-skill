---
title: "MUE-210 -- Launch at login"
description: "This scenario checks Launch at login for MUE-210: the switch adds muesli to the macOS login items and removes it again."
version: 1.0.0.0
---

# MUE-210 -- Launch at login

---

## 1. OVERVIEW

This scenario checks the **Launch at login** switch in the **General** pane. Turning it on must register muesli as a macOS login item. Turning it off must remove it again.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- muesli is installed in the Applications folder and open.
- The dashboard window is open on the Settings screen.
- The **Launch at login** switch is off, so the run starts from the same state.
- System Settings is closed.

- Feature ID: MUE-210
- Feature Name: Launch at login
- Scenario Objective: Turning **Launch at login** on adds muesli to the login items and turning it off removes it.
- Exact Prompt: `I want muesli to start by itself when I log in to my Mac and to be able to turn that off again.`

### Exact Command Sequence

1. Click **General** in the settings pane picker.
2. Find the **Launch at login** row and note the position of its switch.
3. Click the switch, so it turns on.
4. Open System Settings.
5. Open the login items list under General.
6. Look for muesli in that list.
7. Return to muesli, then click the **Launch at login** switch, so it turns off.
8. Open the login items list again.

### Expected Signals

- Step 2: the switch is off.
- Step 3: the switch moves to on and stays on. When macOS holds the request for approval, a note that reads **Requires approval in System Settings** appears with an **Open** button and System Settings opens on the login items.
- Step 6: the login items list shows muesli, possibly marked as waiting for approval.
- Step 7: the switch is off.
- Step 8: the list no longer shows muesli or shows it turned off.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the switch stays on, muesli appears in the login items and the switch turns off again when it is clicked.
- FAIL when the switch flips back by itself or muesli never appears in the login items while the switch reads on.

### Failure Triage

1. Click **Open** in the approval note and check muesli is waiting in the login items list.
2. Switch to another screen and back, then check the switch still shows the state it was left in.
3. Quit muesli and open it again, then check the switch matches the login items list.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example a copy of muesli that runs outside the Applications folder, where macOS refuses the login item.
- Undo: turn the **Launch at login** switch off and close System Settings.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/launch-at-login.md`](../../feature-catalog/app-shell/launch-at-login.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-210
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/launch-at-login.md`
