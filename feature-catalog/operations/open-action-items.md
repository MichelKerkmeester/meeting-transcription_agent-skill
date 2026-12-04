---
title: "Open action items"
description: "A roll-up of the unticked action items across a period, grouped by owner, with the meeting each one came from."
trigger_phrases:
  - "open action items"
  - "what's open for me"
  - "to-dos from meetings"
  - "collect_meetings.py --open-actions"
version: 1.0.0.0
---

# Open action items (collect_meetings.py --open-actions)

## 1. OVERVIEW

A roll-up of the unticked action items across a period, grouped by owner, with the meeting each one came from.

Muesli keeps action items inside each meeting's notes and has no task list of its own. This roll-up is how the operator sees what is still open across the week.

---

## 2. HOW IT WORKS

`python3 -I scripts/collect_meetings.py --from MON --to D --open-actions` returns only meetings that hold an unticked `- [ ]` line. It reads those lines from the Action Items section of each summary and from anywhere in the operator's written notes. It labels the second kind `(written notes)`. It reads no other heading. When a summary holds a `Commitments`, `Next Steps` or `Decision and Next Steps` section, the collector prints one warning per meeting and heading on stderr and leaves the output unchanged. Markdown and JSON output carry the same set of meetings. The session groups the items by owner, the operator first, each with its meeting and date.

An item counts as done only when the operator says so. Ticking it follows the notes editing paths: a summary item through `muesli-cli meetings update-notes`, a written-notes item in the app or with Muesli closed.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `scripts/collect_meetings.py` | Script | Finds unticked lines in summaries and written notes |
| `references/recaps-and-actions.md` | Shared | Grouping rules and how an item is ticked |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/operations/open-action-items.md` | Manual playbook | Rolls up a week and checks every item is open and sourced |
| `manual-testing-playbook/notes-and-templates/tick-action-item.md` | Manual playbook | Ticks one item and checks only that line changed |

---

## 4. SOURCE METADATA

- Group: Operations
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `operations/open-action-items.md`

Related references:
- [meeting-recaps.md](meeting-recaps.md) - the recap built from the same notes
- [library-status-check.md](library-status-check.md) - the check that runs first
