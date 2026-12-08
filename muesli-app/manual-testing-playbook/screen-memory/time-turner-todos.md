---
title: "MUE-152 -- Recap to-dos"
description: "This scenario checks Recap to-dos for MUE-152: the follow-ups a saved recap turns into to-dos, the reminder menu and the delete prompt"
version: 1.0.0.0
---

# MUE-152 -- Recap to-dos

---

## 1. OVERVIEW

This scenario checks the to-do list built from the follow-ups of a saved recap, its reminder menu and its delete prompt. A to-do is how a recap turns into work that survives the day. The reminder notification needs twelve hours to come due, so this run checks the menu and the reminder line only.

---

## 2. SCENARIO CONTRACT

Needs: none

Preconditions:
- Muesli is installed and open.
- A saved recap for today exists with at least one item under **Possible follow-ups**. The **Recap** scenario creates one.

- Feature ID: MUE-152
- Feature Name: Recap to-dos
- Scenario Objective: A recap follow-up becomes a to-do whose bell menu sets and clears a reminder, whose trash button asks before it deletes and whose circle completes it.
- Exact Prompt: `I want to set a reminder on the follow-up from my recap and then clear it again.`

### Exact Command Sequence

1. Open Muesli and click **Time Turner** in the sidebar.
2. Click the **Recap** tab.
3. Click the button beside **Possible follow-ups**, whose help text reads **View to-dos**.
4. Click the bell button at the right of the first to-do, whose help text reads **Repeats while muesli is running until completed or turned off**.
5. Choose **Every 12 hours**.
6. Click the same bell button and choose **Off**.
7. Click the trash button at the right of the row, whose help text reads **Delete to-do**.
8. Click **Cancel**.
9. Click the empty circle at the left of the row.

### Expected Signals

- Step 1: a page titled **Time Turner** opens.
- Step 2: the **Daily recap** heading and the recap content show under the tabs.
- Step 3: the **To-dos** tab opens with the **Open to-dos** heading, **Newest first** at the right and the follow-up as a row.
- Step 4: a menu opens with **Every 12 hours** and **Every 24 hours**.
- Step 5: a second line appears under the title with the next reminder time and the bell gains a dot.
- Step 6: that line disappears, the bell loses its dot and the menu now lists only **Every 12 hours** and **Every 24 hours**.
- Step 7: an alert titled **Delete to-do?** opens with the text **This removes the to-do and its reminders. Your recap is kept.** and the buttons **Cancel** and **Delete**.
- Step 8: the alert closes and the row is still listed.
- Step 9: the row leaves the open list and the count of the completed section below the open rows is one higher than before.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the follow-up appears as a to-do, the bell menu adds and clears a reminder line, the trash button asks before it deletes and the circle completes the row
- FAIL when the follow-up never appears as a to-do, the bell menu adds no reminder line, **Off** leaves a reminder behind, the trash button deletes without the **Delete to-do?** alert or the circle leaves the row open

### Failure Triage

1. Check the **Recap** tab still shows **Possible follow-ups**.
2. Check the bottom of the recap panel says the recap is saved on this Mac rather than temporary.
3. Quit and reopen Muesli and check the row is still listed under **Open to-dos**.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example no saved recap holds a follow-up, so the **To-dos** tab shows the note **No open to-dos. Follow-ups from saved recaps appear here.** with no rows under it.
- Undo: Open the completed section and click the filled circle to reopen the to-do. The reminder was cleared in step 6 and the delete was cancelled in step 8.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`screen-memory/time-turner-todos.md`](../../feature-catalog/screen-memory/time-turner-todos.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Screen memory
- Playbook ID: MUE-152
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `screen-memory/time-turner-todos.md`
