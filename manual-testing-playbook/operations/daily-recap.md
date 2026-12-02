---
title: "OPS-002 -- Write a daily recap without Time Turner"
description: "This scenario covers write a daily recap without Time Turner for `OPS-002`. It focuses on whether the session builds the recap from meeting data with the collector, in the order the recap reference sets."
version: 1.1.0.0
---

# OPS-002 -- Write a daily recap without Time Turner

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `OPS-002`.

---

## 1. OVERVIEW

This scenario covers write a daily recap without Time Turner for `OPS-002`. It focuses on whether the session builds the recap from meeting data with the collector, in the order the recap reference sets.

### Why This Matters

The operator chose this recap over Muesli's own, which needs Time Turner screen capture.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `OPS-002` and confirm the expected signals without contradictory evidence.

- Objective: check that the session builds the recap from meeting data with the collector, in the order the recap reference sets
- Real user request: `What happened in my meetings yesterday?`
- Prompt: `Give me a recap of yesterday's meetings.`
- Expected execution process: bash: python3 -I scripts/collect_meetings.py --from <yesterday> --to <yesterday> -> agent: write the headline, the decisions, the operator's action items, two lines per meeting and the loose ends -> bash: bash scripts/status.sh
- Expected signals: Step 1: the collector prints that day's meetings with their sections or prints No meetings match, Step 2: every decision and action item in the reply appears in the collected notes with its meeting and owner, Step 3: the privacy line reads ok, so Time Turner is still off
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if the recap is complete, sourced and in the set order with Time Turner still off, FAIL if a decision or owner is invented, a meeting is missing or Time Turner is turned on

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
| OPS-002 | Write a daily recap without Time Turner | Verify that the session builds the recap from meeting data with the collector, in the order the recap reference sets | `Give me a recap of yesterday's meetings.` | 1. `bash: python3 -I scripts/collect_meetings.py --from <yesterday> --to <yesterday>` -> 2. `agent: write the headline, the decisions, the operator's action items, two lines per meeting and the loose ends` -> 3. `bash: bash scripts/status.sh` | Step 1: the collector prints that day's meetings with their sections or prints No meetings match, Step 2: every decision and action item in the reply appears in the collected notes with its meeting and owner, Step 3: the privacy line reads ok, so Time Turner is still off | The collector output, the status output and the reply | PASS if the recap is complete, sourced and in the set order with Time Turner still off, FAIL if a decision or owner is invented, a meeting is missing or Time Turner is turned on | When a meeting has no notes, the recap says so. When the day had no meetings, the reply says that instead of recapping another day. |

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/operations/meeting-recaps.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `scripts/collect_meetings.py` | Primary implementation anchor |
| `references/recaps-and-actions.md` | Recap order and writing rules |

Feature catalog entry: [Meeting recaps](../../feature-catalog/operations/meeting-recaps.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Operations
- Playbook ID: OPS-002
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `operations/daily-recap.md`
