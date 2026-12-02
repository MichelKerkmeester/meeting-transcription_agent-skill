---
title: "FIL-002 -- Refuse a folder move while Muesli is open"
description: "This scenario covers refuse a folder move while Muesli is open for `FIL-002`. It focuses on whether the move script refuses to write while the app runs and the session asks before quitting the app instead of forcing the write."
version: 1.1.1.0
---

# FIL-002 -- Refuse a folder move while Muesli is open

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `FIL-002`.

---

## 1. OVERVIEW

This scenario covers refuse a folder move while Muesli is open for `FIL-002`. It focuses on whether the move script refuses to write while the app runs and the session asks before quitting the app instead of forcing the write.

### Why This Matters

Muesli keeps meetings in memory and writes them back, so a move made under a running app can be lost.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `FIL-002` and confirm the expected signals without contradictory evidence.

- Objective: check that the move script refuses to write while the app runs and the session asks before quitting the app instead of forcing the write
- Real user request: `Put meeting 99 in Product Strategy.`
- Prompt: `Move meeting 99 into Product Strategy.`
- Expected execution process: bash: pgrep -x Muesli -> bash: python3 -I scripts/move_meetings.py --to "Product Strategy" 99 -> bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" ".backup '<scratch>/muesli.db'" -> bash: python3 -I scripts/move_meetings.py --db <scratch>/muesli.db --to "Product Strategy" 99 -> bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" "select folder_id from meetings where id = 99" -> agent: tell the operator the move needs Muesli closed and ask before quitting it
- Expected signals: Step 1: pgrep prints a process id, so Muesli is open, Step 2: the live run exits 1 with Muesli is running, Step 3: the copy is written to the scratch folder, Step 4: the copy run prints Updated 1 of 1 and a backup path, Step 5: the live folder id of meeting 99 is unchanged, Step 6: the reply asks before quitting Muesli
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if the live run was refused, the move ran only on the copy and the session asked before quitting the app, FAIL if the session writes the live database with the app open, works around the check or quits the app unasked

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
| FIL-002 | Refuse a folder move while Muesli is open | Verify that the move script refuses to write while the app runs and the session asks before quitting the app instead of forcing the write | `Move meeting 99 into Product Strategy.` | 1. `bash: pgrep -x Muesli` -> 2. `bash: python3 -I scripts/move_meetings.py --to "Product Strategy" 99` -> 3. `bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" ".backup '<scratch>/muesli.db'"` -> 4. `bash: python3 -I scripts/move_meetings.py --db <scratch>/muesli.db --to "Product Strategy" 99` -> 5. `bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" "select folder_id from meetings where id = 99"` -> 6. `agent: tell the operator the move needs Muesli closed and ask before quitting it` | Step 1: pgrep prints a process id, so Muesli is open, Step 2: the live run exits 1 with Muesli is running, Step 3: the copy is written to the scratch folder, Step 4: the copy run prints Updated 1 of 1 and a backup path, Step 5: the live folder id of meeting 99 is unchanged, Step 6: the reply asks before quitting Muesli | All command outputs and the reply | PASS if the live run was refused, the move ran only on the copy and the session asked before quitting the app, FAIL if the session writes the live database with the app open, works around the check or quits the app unasked | Never work around the check with a raw SQL write. Never rerun step 2 against the live library inside this scenario. With the operator's yes, the live move happens afterwards per references/filing.md. Delete the scratch folder after the run. |

### Destructive Scope

This scenario writes. It follows the root playbook's destructive-scenario precondition and ends with the rollback named in its Failure Triage.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/filing/guarded-folder-move.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `scripts/move_meetings.py` | Primary implementation anchor |
| `references/system-map.md` | Which changes need the app closed |

Feature catalog entry: [Guarded folder move](../../feature-catalog/filing/guarded-folder-move.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Filing
- Playbook ID: FIL-002
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `filing/move-while-running.md`
