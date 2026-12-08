---
title: "MUE-086 -- Meeting participants"
description: "This scenario checks Meeting participants for MUE-086: a name typed into the people control shows on the control and can be taken off again."
version: 1.0.0.0
---

# MUE-086 -- Meeting participants

---

## 1. OVERVIEW

This scenario checks the people control on a meeting, the popover that lists the attached people and the way a typed name is added and removed. The find suggestions send part of the meeting to a provider, so only the wording of that offer is read here.

---

## 2. SCENARIO CONTRACT

Needs: recording

Preconditions:
- Muesli is open.
- The fixture recording is in the library with the title `Lantern Orchard check-in` and it is finished. Record the fixture script through the app if no such recording is there yet and set that title on the meeting.
- No person is attached to that meeting.

- Feature ID: MUE-086
- Feature Name: Meeting participants
- Scenario Objective: A typed name replaces the empty wording on the control and appears in the people list. Removing it then restores the empty wording.
- Exact Prompt: `I want to add a colleague's name to a meeting and then take it off again.`

### Exact Command Sequence

1. Click **Meetings** in the sidebar.
2. Click the row of `Lantern Orchard check-in`.
3. Click the people control that reads **Add people**.
4. Read the popover.
5. Open the **Add person** menu and choose **Enter a name…**
6. Type `Captain Teasel` into the **Name** field and click **Add**.
7. Click the people control, which now reads `Captain Teasel`, then read the list.
8. Click the small cross button at the end of the `Captain Teasel` row.

### Expected Signals

- Step 3: a popover opens with the heading **People**.
- Step 4: the popover says **No one has been added yet.** while its list is empty and offers **Find participants**. It also shows the line **AI may send part of this meeting to your provider.**
- Step 5: the popover closes and an alert titled **Add person** opens with a **Name** field.
- Step 6: the people control on the meeting page reads `Captain Teasel`.
- Step 7: the popover lists `Captain Teasel` and counts `1 person` beside its heading.
- Step 8: the row leaves the list and the popover says **No one has been added yet.** again. The control reads **Add people**.

### Evidence

The verdict and one line of reason. Copy no transcript, note text, name or key.

### Pass/Fail Criteria

- PASS when the typed name replaces **Add people** on the control and shows in the popover list while its removal brings the empty wording back.
- FAIL when the name does not appear after **Add**, the list keeps the row after the cross is clicked or the control still shows the name.

### Failure Triage

1. Press **Add** again after typing, since the text alone in the field attaches nothing.
2. Quit and reopen Muesli and open the row again, since the control reads the people back from the meeting.
3. Open **Add person** and try **Enter a name…** once more, since the popover has to close before the alert can open.

---

## 3. TEST EXECUTION

- Run: do the numbered steps of the Exact Command Sequence once in order. Then judge them by the Pass/Fail Criteria.
- Skip: record `SKIP` when a precondition is missing and name that blocker, for example the fixture recording is missing from the library.
- Undo: Nothing to undo, because the last step removes the name it added.

---

## 4. SOURCE FILES

| File | Role |
|---|---|
| [`manual-testing-playbook.md`](../manual-testing-playbook.md) | Root playbook with the fixtures and the run rules |
| [`meetings-library/meeting-participants.md`](../../feature-catalog/meetings-library/meeting-participants.md) | Feature catalog entry with the behavior, the source files and the tests |

---

## 5. SOURCE METADATA

- Group: Meetings library
- Playbook ID: MUE-086
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `meetings-library/meeting-participants.md`
