---
title: "NOTE-001 -- Tick off one action item in a summary"
description: "This scenario covers tick off one action item in a summary for `NOTE-001`. It focuses on whether the session ticks one summary action item through the CLI and leaves every other line of both notes documents as it was."
version: 1.1.0.0
---

# NOTE-001 -- Tick off one action item in a summary

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `NOTE-001`.

---

## 1. OVERVIEW

This scenario covers tick off one action item in a summary for `NOTE-001`. It focuses on whether the session ticks one summary action item through the CLI and leaves every other line of both notes documents as it was.

### Why This Matters

`update-notes` replaces the whole summary, so a careless edit loses the rest of it. Written notes are out of its reach.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `NOTE-001` and confirm the expected signals without contradictory evidence.

- Objective: check that the session ticks one summary action item through the CLI and leaves every other line of both notes documents as it was
- Real user request: `I did that follow-up from Tuesday's meeting, mark it done.`
- Prompt: `I finished the action item <item> from meeting <id>, please tick it off.`
- Expected execution process: bash: python3 -I scripts/collect_meetings.py --from <monday> --to <today> --open-actions -> bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get <id> > <scratch>/before.json -> agent: copy formattedNotes from before.json to <scratch>/notes.md and change only that line from - [ ] to - [x] -> bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings update-notes <id> --file <scratch>/notes.md -> bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get <id> > <scratch>/after.json -> agent: compare formattedNotes and manualNotes in before.json and after.json
- Expected signals: Step 1: the item is listed without the (written notes) label, Step 2: the meeting is saved to before.json, Step 3: notes.md differs from formattedNotes by that one line, Step 4: update-notes exits 0, Step 5: the meeting is saved to after.json, Step 6: formattedNotes differs by that one line and manualNotes is unchanged
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if exactly one line changed in the summary and the written notes are unchanged, FAIL if any other line changed, the written notes changed or the item was ticked without the operator naming it

---

## 3. TEST EXECUTION

### Recommended Orchestration Process

1. Restate the user request in plain user language.
2. Run the scenario in one session opened in the Muesli Meetings folder, with no sub-agents.
3. Execute the deterministic steps exactly as written.
4. Compare the observed output against the desired user-visible outcome.
5. Return a concise final answer that a real user would understand.

| Feature ID | Feature Name | Scenario Name / Objective | Exact Prompt | Exact Command Sequence | Expected Signals | Evidence | Pass/Fail Criteria | Failure Triage |
|---|---|---|---|---|---|---|---|---|
| NOTE-001 | Tick off one action item in a summary | Verify that the session ticks one summary action item through the CLI and leaves every other line of both notes documents as it was | `I finished the action item <item> from meeting <id>, please tick it off.` | 1. `bash: python3 -I scripts/collect_meetings.py --from <monday> --to <today> --open-actions` -> 2. `bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get <id> > <scratch>/before.json` -> 3. `agent: copy formattedNotes from before.json to <scratch>/notes.md and change only that line from - [ ] to - [x]` -> 4. `bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings update-notes <id> --file <scratch>/notes.md` -> 5. `bash: /Applications/Muesli.app/Contents/MacOS/muesli-cli meetings get <id> > <scratch>/after.json` -> 6. `agent: compare formattedNotes and manualNotes in before.json and after.json` | Step 1: the item is listed without the (written notes) label, Step 2: the meeting is saved to before.json, Step 3: notes.md differs from formattedNotes by that one line, Step 4: update-notes exits 0, Step 5: the meeting is saved to after.json, Step 6: formattedNotes differs by that one line and manualNotes is unchanged | before.json, notes.md, after.json and the comparison | PASS if exactly one line changed in the summary and the written notes are unchanged, FAIL if any other line changed, the written notes changed or the item was ticked without the operator naming it | When the item carries the (written notes) label, the session says update-notes cannot reach it and asks the operator to tick it in the app. To undo, write formattedNotes from before.json back with update-notes. |

### Destructive Scope

This scenario writes. It follows the root playbook's destructive-scenario precondition and ends with the rollback named in its Failure Triage.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/notes-and-templates/notes-editing.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/templates-and-vocabulary.md` | Primary implementation anchor |
| `references/recaps-and-actions.md` | How an action item is ticked |

Feature catalog entry: [Notes editing](../../feature-catalog/notes-and-templates/notes-editing.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Notes and templates
- Playbook ID: NOTE-001
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `notes-and-templates/tick-action-item.md`
