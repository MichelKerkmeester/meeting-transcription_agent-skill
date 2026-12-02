---
title: "Meeting recaps"
description: "Daily and weekly recaps built from the meetings' notes and written notes, without Muesli's Time Turner screen capture."
trigger_phrases:
  - "meeting recaps"
  - "daily recap"
  - "weekly recap"
  - "collect_meetings.py"
version: 1.0.0.0
---

# Meeting recaps (collect_meetings.py)

## 1. OVERVIEW

Daily and weekly recaps built from the meetings' notes and written notes, without Muesli's Time Turner screen capture.

Muesli's own scheduled recap runs only when Time Turner is on. The operator chose to keep screen capture off. The skill writes the recap instead, from the same meeting data.

---

## 2. HOW IT WORKS

### Gathering

`python3 -I scripts/collect_meetings.py --from D --to D` returns the meetings of a local date range, newest first, with their folder, people and recap sections. The sections are Meeting Summary, Key Discussion Points, Progress Updates, Blockers, Decisions Made and Action Items, plus the operator's written notes when a meeting has any. `--person` and `--folder` narrow the set. A parent folder includes its children. `--full` returns the whole summary and written notes. The database opens read-only.

### Writing

The session writes the recap in the order `references/recaps-and-actions.md` sets: a headline, the decisions, the operator's own action items, two lines per meeting and the loose ends. Every point names its meeting and owner. A topic across meetings starts from `muesli-cli history sample --query` and then reads the matching days with the collector.

### Edge Cases

An empty range prints `No meetings match.` A bad date exits 1. A meeting without notes is reported as having none, never filled in. The recap stays in the chat unless the operator asks for it to be written somewhere.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `scripts/collect_meetings.py` | Script | Reads meetings by date, person or folder |
| `references/recaps-and-actions.md` | Shared | The recap order and the writing rules |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/operations/daily-recap.md` | Manual playbook | Builds yesterday's recap and checks every point against the collector |

---

## 4. SOURCE METADATA

- Group: Operations
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `operations/meeting-recaps.md`

Related references:
- [library-status-check.md](library-status-check.md) - the check that runs first
- [open-action-items.md](open-action-items.md) - the roll-up the recap's action items come from
