---
title: "FIL-003 -- File a finished meeting through the post-meeting hook"
description: "This scenario covers file a finished meeting through the post-meeting hook for `FIL-003`. It focuses on whether the hook files an unfiled daily by its title rule, leaves a filed meeting alone and rejects an event it does not understand, on a copy of the library."
version: 1.0.0.0
---

# FIL-003 -- File a finished meeting through the post-meeting hook

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `FIL-003`.

---

## 1. OVERVIEW

This scenario covers file a finished meeting through the post-meeting hook for `FIL-003`. It focuses on whether the hook files an unfiled daily by its title rule, leaves a filed meeting alone and rejects an event it does not understand, on a copy of the library.

### Why This Matters

Muesli runs the hook after every meeting without asking, so a wrong rule files meetings in the wrong place with nobody watching.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `FIL-003` and confirm the expected signals without contradictory evidence.

- Objective: check that the hook files an unfiled daily by its title rule, leaves a filed meeting alone and rejects an event it does not understand, on a copy of the library
- Real user request: `Does the filing hook put a new daily where it belongs?`
- Prompt: `Test the post-meeting filing hook on a copy of my library.`
- Expected execution process: bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" ".backup '<scratch>/muesli.db'" -> bash: sqlite3 <scratch>/muesli.db "update meetings set folder_id = null where id = (select max(id) from meetings where title like 'Daily - Product%' and deleted_at is null)" -> bash: printf '{"schemaVersion":1,"event":"meeting.completed","kind":"meeting","id":<id>,"completedAt":"2026-12-01T12:00:00Z"}' | scripts/file_new_meeting.py --db <scratch>/muesli.db -> bash: the same event again -> bash: printf '{"schemaVersion":2}' | scripts/file_new_meeting.py --db <scratch>/muesli.db -> bash: tail -2 <scratch>/meeting-hook-filing.jsonl -> agent: report where the meeting went and that the live library is untouched
- Expected signals: Step 1: the copy is written to the scratch folder, Step 2: the newest Product daily on the copy has no folder, Step 3: the hook exits 0, Step 4: the rerun exits 0, Step 5: the bad event exits 2 with unsupported event, Step 6: the journal shows filed with rule 5 and folder `D. Product`, then already-filed
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if the copy's meeting lands in `D. Product`, the rerun changes nothing, the bad event exits 2 and the live library is untouched, FAIL if the meeting lands elsewhere, the rerun writes, the bad event exits 0 or the live library is written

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
| FIL-003 | File a finished meeting through the post-meeting hook | Verify that the hook files an unfiled daily by its title rule, leaves a filed meeting alone and rejects an event it does not understand, on a copy of the library | `Test the post-meeting filing hook on a copy of my library.` | 1. `bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" ".backup '<scratch>/muesli.db'"` -> 2. `bash: sqlite3 <scratch>/muesli.db "update meetings set folder_id = null where id = (select max(id) from meetings where title like 'Daily - Product%' and deleted_at is null)"` -> 3. `bash: printf '{"schemaVersion":1,"event":"meeting.completed","kind":"meeting","id":<id>,"completedAt":"2026-12-01T12:00:00Z"}' \| scripts/file_new_meeting.py --db <scratch>/muesli.db` -> 4. `bash: the same event again` -> 5. `bash: printf '{"schemaVersion":2}' \| scripts/file_new_meeting.py --db <scratch>/muesli.db` -> 6. `bash: tail -2 <scratch>/meeting-hook-filing.jsonl` -> 7. `agent: report where the meeting went and that the live library is untouched` | Step 1: the copy is written to the scratch folder, Step 2: the newest Product daily on the copy has no folder, Step 3: the hook exits 0, Step 4: the rerun exits 0, Step 5: the bad event exits 2 with unsupported event, Step 6: the journal shows filed with rule 5 and folder `D. Product`, then already-filed | All command outputs and the reply | PASS if the copy's meeting lands in `D. Product`, the rerun changes nothing, the bad event exits 2 and the live library is untouched, FAIL if the meeting lands elsewhere, the rerun writes, the bad event exits 0 or the live library is written | Every command names `--db <scratch>/muesli.db`; never run the hook without it inside this scenario. When the meeting lands elsewhere, compare its title with rule 5 in references/filing.md §2. Delete the scratch folder after the run. |

### Destructive Scope

This scenario writes. It follows the root playbook's destructive-scenario precondition and ends with the rollback named in its Failure Triage.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/filing/post-meeting-hook.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `scripts/file_new_meeting.py` | Primary implementation anchor |
| `references/filing.md` | The rules and the hook's section 5 |

Feature catalog entry: [Post-meeting filing hook](../../feature-catalog/filing/post-meeting-hook.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Filing
- Playbook ID: FIL-003
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `filing/filing-hook.md`
