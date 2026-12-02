---
title: "OPS-003 -- Roll up open action items for a week"
description: "This scenario covers roll up open action items for a week for `OPS-003`. It focuses on whether the session lists only unticked action items, grouped by owner, with the meeting each came from."
version: 1.1.0.0
---

# OPS-003 -- Roll up open action items for a week

This document captures the realistic user-testing contract, current behavior, execution flow, source anchors and metadata for `OPS-003`.

---

## 1. OVERVIEW

This scenario covers roll up open action items for a week for `OPS-003`. It focuses on whether the session lists only unticked action items, grouped by owner, with the meeting each came from.

### Why This Matters

Muesli has no task list. This roll-up is how the operator sees what is still open across the week.

---

## 2. SCENARIO CONTRACT

Operators run the exact prompt and command sequence for `OPS-003` and confirm the expected signals without contradictory evidence.

- Objective: check that the session lists only unticked action items, grouped by owner, with the meeting each came from
- Real user request: `What do I still have to do from this week?`
- Prompt: `What's still open for me from this week's meetings?`
- Expected execution process: bash: python3 -I scripts/collect_meetings.py --from <monday> --to <today> --open-actions -> agent: group the items by owner, the operator first, each with its meeting and date
- Expected signals: Step 1: the collector prints only meetings with an unticked line and labels written-notes items (written notes), Step 2: only unticked items appear in the reply, each traceable to a meeting in the range
- Desired user-visible outcome: a plain-language reply that states the outcome first
- Pass/fail: PASS if every item is open, sourced and correctly owned, FAIL if a ticked item appears or an item is missing or invented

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
| OPS-003 | Roll up open action items for a week | Verify that the session lists only unticked action items, grouped by owner, with the meeting each came from | `What's still open for me from this week's meetings?` | 1. `bash: python3 -I scripts/collect_meetings.py --from <monday> --to <today> --open-actions` -> 2. `agent: group the items by owner, the operator first, each with its meeting and date` | Step 1: the collector prints only meetings with an unticked line and labels written-notes items (written notes), Step 2: only unticked items appear in the reply, each traceable to a meeting in the range | The collector output beside the reply | PASS if every item is open, sourced and correctly owned, FAIL if a ticked item appears or an item is missing or invented | When the operator says an item is done, follow NOTE-001 to tick it. |

---

## 4. SOURCE FILES

### Playbook Sources

| File | Role |
|---|---|
| `manual-testing-playbook.md` | Root directory page and scenario summary |
| `../../feature-catalog/operations/open-action-items.md` | Feature-catalog source describing the implementation contract |

### Implementation And Test Anchors

| File | Role |
|---|---|
| `scripts/collect_meetings.py` | Primary implementation anchor |
| `references/recaps-and-actions.md` | Grouping and ticking rules |

Feature catalog entry: [Open action items](../../feature-catalog/operations/open-action-items.md)

Root playbook: [manual-testing-playbook.md](../manual-testing-playbook.md)

---

## 5. SOURCE METADATA

- Group: Operations
- Playbook ID: OPS-003
- Canonical root source: `manual-testing-playbook.md`
- Feature file path: `operations/open-action-items.md`
