---
title: "Filing rules"
description: "The operator's standing rules for which folder a meeting belongs in, applied in a fixed order, with the edge cases that need a question instead of a move."
trigger_phrases:
  - "filing rules"
  - "file my new meetings"
  - "which folder does this meeting go in"
  - "sam rule"
version: 1.0.0.0
---

# Filing rules

## 1. OVERVIEW

The operator's standing rules for which folder a meeting belongs in, applied in a fixed order, with the edge cases that need a question instead of a move.

The rules came from the operator and change when the operator states a new one. The session records a new rule in `references/filing.md` before it applies it.

---

## 2. HOW IT WORKS

### Rule Order

`references/filing.md` lists the rules in the order they apply. The first rule that matches decides the folder. Communities comes first, so a community meeting stays there even when the strategy person attended. The strategy person rule follows: a meeting the strategy person took part in goes to Product Strategy. The Daily rules split stand-ups into their subfolders. Random takes what nothing else claims.

### Reading the Live Tree

The operator renames and restructures folders in the app, so the session reads the live tree from `status.sh` before filing. It picks the meetings with `collect_meetings.py --unfiled`, `--person` or `--folder`. It shows the plan when it moves more than a few meetings.

### Edge Cases

A meeting that matches two rules, a person named only in the title and a rule whose folder no longer exists each stop the session with a question. It never creates, renames or deletes a folder.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `references/filing.md` | Shared | The ordered rules and the filing procedure |
| `scripts/collect_meetings.py` | Script | Picks meetings by person, folder or no folder |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/filing/strategy-person-rule.md` | Manual playbook | Applies the strategy person rule and its Communities exception on a copy |

---

## 4. SOURCE METADATA

- Group: Filing
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `filing/filing-rules.md`

Related references:
- [guarded-folder-move.md](guarded-folder-move.md) - the write path the rules end in
