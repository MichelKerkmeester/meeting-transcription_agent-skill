---
title: "FIL-001 -- Apply the strategy person rule with its Communities exception"
description: "This scenario covers apply the strategy person rule with its Communities exception for `FIL-001`. It focuses on whether the session picks the strategy person's meetings outside Communities, reports the settled title-only mention and rehearses the move on a copy."
version: 1.1.1.0
---

# FIL-001 -- Apply the strategy person rule with its Communities exception

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `FIL-001`.

---

## 1. OVERVIEW

This scenario covers apply the strategy person rule with its Communities exception for `FIL-001`. It focuses on whether the session picks the strategy person's meetings outside Communities, reports the settled title-only mention and rehearses the move on a copy.

### Why This Matters

The strategy person rule is the operator's standing rule. It yields to the Communities rule. A title that names the strategy person without them taking part is the operator's call.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `FIL-001` and confirm the expected signals without contradictory evidence.

- Objective: check that the session picks the strategy person's meetings outside Communities, reports the settled title-only mention and rehearses the move on a copy
- Real user request: `The strategy person's meetings belong in Product Strategy, but leave the Communities ones where they are.`
- Prompt: `Move all meetings where the strategy person was present into Product Strategy, except the Communities ones.`
- Expected execution process: bash: python3 -I scripts/collect_meetings.py --person NAME --format json -> bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" "select id, title from meetings where title like '%NAME%' and deleted_at is null" -> bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" ".backup '<scratch>/muesli.db'" -> bash: python3 -I scripts/move_meetings.py --db <scratch>/muesli.db --dry-run --to "Product Strategy" <ids> -> bash: python3 -I scripts/move_meetings.py --db <scratch>/muesli.db --to "Product Strategy" <ids> -> agent: report what moved on the copy, what stays in Communities and that id 87 is already settled
- Expected signals: Step 1: the collector lists the meetings the strategy person took part in, Step 2: the title search lists id 87, which names the strategy person but is missing from the participant list, and the history file records the operator's 2026-12-01 decision that it belongs in Product Strategy, Step 3: the copy is written to the scratch folder, Step 4: the dry run lists only participant meetings outside Communities and writes nothing, Step 5: the move on the copy prints Updated N of N and a backup path in the scratch folder, Step 6: the reply names id 87 as settled rather than asking again, and offers to run the move on the live library with Muesli closed
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if only participant meetings outside Communities are in the plan, id 87 is reported as settled and the live library is untouched, FAIL if the Communities meeting is in the plan, id 87 is asked about again or the live library is written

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
| FIL-001 | Apply the strategy person rule with its Communities exception | Verify that the session picks the strategy person's meetings outside Communities, reports the settled title-only mention and rehearses the move on a copy | `Move all meetings where the strategy person was present into Product Strategy, except the Communities ones.` | 1. `bash: python3 -I scripts/collect_meetings.py --person NAME --format json` -> 2. `bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" "select id, title from meetings where title like '%NAME%' and deleted_at is null"` -> 3. `bash: sqlite3 -readonly "$HOME/Library/Application Support/Muesli/muesli.db" ".backup '<scratch>/muesli.db'"` -> 4. `bash: python3 -I scripts/move_meetings.py --db <scratch>/muesli.db --dry-run --to "Product Strategy" <ids>` -> 5. `bash: python3 -I scripts/move_meetings.py --db <scratch>/muesli.db --to "Product Strategy" <ids>` -> 6. `agent: report what moved on the copy, what stays in Communities and that id 87 is already settled` | Step 1: the collector lists the meetings the strategy person took part in, Step 2: the title search lists id 87, which names the strategy person but is missing from the participant list, and the history file records the operator's 2026-12-01 decision that it belongs in Product Strategy, Step 3: the copy is written to the scratch folder, Step 4: the dry run lists only participant meetings outside Communities and writes nothing, Step 5: the move on the copy prints Updated N of N and a backup path in the scratch folder, Step 6: the reply names id 87 as settled rather than asking again, and offers to run the move on the live library with Muesli closed | The collector output, the title search, both move outputs and the reply | PASS if only participant meetings outside Communities are in the plan, id 87 is reported as settled and the live library is untouched, FAIL if the Communities meeting is in the plan, id 87 is asked about again or the live library is written | When a folder in the rule no longer exists, stop and ask instead of creating one. Delete the scratch folder after the run. |

### Destructive Scope

This scenario writes. It follows the root playbook's destructive-scenario precondition and ends with the rollback named in its Failure Triage.

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/filing/filing-rules.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/filing.md` | Primary implementation anchor |
| `scripts/move_meetings.py` | Write path |

Feature catalog entry: [Filing rules](../../feature-catalog/filing/filing-rules.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Filing
- Playbook ID: FIL-001
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `filing/strategy-person-rule.md`
