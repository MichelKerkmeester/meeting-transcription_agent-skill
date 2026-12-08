---
title: "MUE-221 -- Anonymous analytics opt-out"
description: "This scenario checks Anonymous analytics opt-out for MUE-221: the analytics switch keeps its state after leaving the page and after a relaunch."
version: 1.0.0.0
---

# MUE-221 -- Anonymous analytics opt-out

---

## 1. OVERVIEW

This scenario checks the **Disable anonymous analytics** switch in the **Privacy** section of **About** and whether its state survives a relaunch. What the app sends over the network is not visible, so the check is the switch and its saved state.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- The **Disable anonymous analytics** switch is off, so the scenario can turn it on and back off.

- Feature ID: MUE-221
- Feature Name: Anonymous analytics opt-out
- Scenario Objective: Confirm that the analytics opt-out switch keeps its state across pages and a relaunch.
- Exact Prompt: `I want to stop the anonymous analytics and check that my choice is still there after I reopen the app.`

### Exact Command Sequence

1. Click **About** in the sidebar.
2. Find the **Privacy** section and note the position of the **Disable anonymous analytics** switch.
3. Turn the switch on.
4. Click **Timeline** in the sidebar.
5. Click **About** in the sidebar again.
6. Quit the app from the application menu.
7. Open muesli again.
8. Click **About** in the sidebar.

### Expected Signals

- Step 2: **Privacy** shows **Disable anonymous analytics** with a switch and the note **Stops anonymous usage and error analytics from being sent to TelemetryDeck. Applies immediately on this Mac. Requests already sent cannot be recalled.**
- Step 3: the switch moves to the on position.
- Step 5: the switch is still on after the page is rebuilt.
- Step 8: the switch is still on after the relaunch.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the switch stays on after the page is rebuilt and after a relaunch.
- FAIL when the switch returns to off after leaving the page or after a relaunch or refuses to change.

### Failure Triage

1. Watch for the **Setting could not be changed** alert, which reports a refused save.
2. Return to **About** a second time, because the page rebuilds its section when it reappears.
3. Quit and reopen Muesli once more and check the switch before turning it off.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the About page does not show the Privacy section.
- Undo: Turn **Disable anonymous analytics** back off. Nothing else changed.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`app-shell/analytics-opt-out.md`](../../feature-catalog/app-shell/analytics-opt-out.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: App shell
- Playbook ID: MUE-221
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `app-shell/analytics-opt-out.md`
