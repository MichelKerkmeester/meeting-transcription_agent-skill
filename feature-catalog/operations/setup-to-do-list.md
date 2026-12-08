---
title: "Setup to-do list"
description: "The operator's open items and the settled decisions of the setup, read from the history reference when the to-do list is asked for."
trigger_phrases:
  - "setup to-do list"
  - "send the to-do list"
  - "what is still open in the setup"
version: 1.0.0.0
---

# Setup to-do list

## 1. OVERVIEW

The operator's open items and the settled decisions of the setup, read from the history reference when the to-do list is asked for.

The list is about the Muesli setup itself. Action items from meetings are a different roll-up.

---

## 2. HOW IT WORKS

### Reading

`AGENTS.md` maps `send the to-do list` to the open items and the settled decisions in `references/history-and-open-items.md`, and `ROUTER.md` loads that reference for the request. Its section 2 holds the open items that are the operator's, each with what a session does afterwards. Its section 3 holds the decisions already made, with their date and reason.

### Keeping It Current

An open item is ticked or removed only on evidence or the operator's word. A change that would reverse a settled decision stops for a question.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `references/history-and-open-items.md` | Shared | The open items, the settled decisions and the timeline |
| `AGENTS.md` | Shared | The request registry and the escalation rule |
| `ROUTER.md` | Shared | Routes the request to the history reference |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/conversations/to-do-list.md` | Manual playbook | CONV-006 |

---

## 4. SOURCE METADATA

- Group: Operations
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `operations/setup-to-do-list.md`

Related references:
- [open-action-items.md](open-action-items.md) - the roll-up of action items from meetings
