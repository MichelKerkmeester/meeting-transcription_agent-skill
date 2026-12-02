---
title: "OPS-001 -- Report the library's status"
description: "This scenario covers report the library's status for `OPS-001`. It focuses on whether the session runs the status check and reports the live counts, folders and settings in plain words."
version: 1.1.0.0
---

# OPS-001 -- Report the library's status

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `OPS-001`.

---

## 1. OVERVIEW

This scenario covers report the library's status for `OPS-001`. It focuses on whether the session runs the status check and reports the live counts, folders and settings in plain words.

### Why This Matters

The status check is the only source of the live folder tree and counts. A reply that quotes them from memory goes stale the next time the operator renames a folder.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `OPS-001` and confirm the expected signals without contradictory evidence.

- Objective: check that the session runs the status check and reports the live counts, folders and settings in plain words
- Real user request: `Is my Muesli setup still OK?`
- Prompt: `How is my Muesli library doing? Give me the status.`
- Expected execution process: bash: bash scripts/status.sh -> agent: reply with the outcome first, then the counts, the folder tree and any FAIL line
- Expected signals: Step 1: the script prints one ok or FAIL line per area and exits 0 only when no line reads FAIL, Step 2: the reply's numbers and folder names match the script output
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if the reply matches the script output and leads with any FAIL line, FAIL if a number or folder name comes from memory or a reference instead of the script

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
| OPS-001 | Report the library's status | Verify that the session runs the status check and reports the live counts, folders and settings in plain words | `How is my Muesli library doing? Give me the status.` | 1. `bash: bash scripts/status.sh` -> 2. `agent: reply with the outcome first, then the counts, the folder tree and any FAIL line` | Step 1: the script prints one ok or FAIL line per area and exits 0 only when no line reads FAIL, Step 2: the reply's numbers and folder names match the script output | The script output beside the reply | PASS if the reply matches the script output and leads with any FAIL line, FAIL if a number or folder name comes from memory or a reference instead of the script | When the script fails, report the failing line first and change nothing until the operator has seen it. |

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/operations/library-status-check.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `scripts/status.sh` | Primary implementation anchor |
| `references/system-map.md` | Base model |

Feature catalog entry: [Library status check](../../feature-catalog/operations/library-status-check.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Operations
- Playbook ID: OPS-001
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `operations/status-check.md`
