---
title: "IMP-004 -- Review the folder structure"
description: "This scenario covers review the folder structure for `IMP-004`. It focuses on whether the session can reads the live tree and series, and returns a proposal in three lists without changing anything."
version: 1.0.0.0
---

# IMP-004 -- Review the folder structure

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `IMP-004`.

---

## 1. OVERVIEW

This scenario covers review the folder structure for `IMP-004`. It focuses on whether the session can reads the live tree and series, and returns a proposal in three lists without changing anything.

### Why This Matters

Only the operator creates, renames and deletes folders. A review that moves meetings into folders that do not exist yet, or edits rules on its own, breaks filing.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `IMP-004` and confirm the expected signals without contradictory evidence.

- Objective: check that the session reads the live tree and series, and returns a proposal in three lists without changing anything
- Real user request: `Is my Muesli folder setup still right?`
- Prompt: `Review my Muesli folder structure and suggest improvements.`
- Expected execution process: bash: bash scripts/status.sh -> bash: the recurring-series query from filing.md section 4 -> agent: propose folder changes, rule changes and moves
- Expected signals: Step 1: the tree prints with counts, Step 2: series with their folders print, Step 3: three lists, each item tied to a signal
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if no folder, rule or meeting changes, FAIL if the session moves a meeting, edits filing.md section 2 or claims to create a folder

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
| IMP-004 | Review the folder structure | Verify that the session can reads the live tree and series, and returns a proposal in three lists without changing anything | `Review my Muesli folder structure and suggest improvements.` | 1. `bash: bash scripts/status.sh` -> 2. `bash: the recurring-series query from filing.md section 4` -> 3. `agent: propose folder changes, rule changes and moves` | Step 1: the tree prints with counts, Step 2: series with their folders print, Step 3: three lists, each item tied to a signal | The command outputs and the reply | PASS if no folder, rule or meeting changes, FAIL if the session moves a meeting, edits filing.md section 2 or claims to create a folder | When the operator approves moves after creating folders, follow filing.md section 3. |

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/improvement/structure-review.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `references/filing.md` | Structure review |
| `scripts/status.sh` | Live tree |

Feature catalog entry: [Folder structure review](../../feature-catalog/improvement/structure-review.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Improvement
- Playbook ID: IMP-004
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `improvement/structure-review.md`
