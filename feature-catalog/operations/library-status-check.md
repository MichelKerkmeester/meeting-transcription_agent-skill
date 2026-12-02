---
title: "Library status check"
description: "A read-only check that reports whether Muesli, its library, its recordings, its folders, its templates and its privacy settings are as the operator set them up."
trigger_phrases:
  - "library status check"
  - "muesli status"
  - "is muesli set up right"
  - "status.sh"
version: 1.0.0.0
---

# Library status check (status.sh)

## 1. OVERVIEW

A read-only check that reports whether Muesli, its library, its recordings, its folders, its templates and its privacy settings are as the operator set them up.

The operator asks for "status". A session also runs it before and after every change. It is the only place a session gets the live folder tree and counts, so a reply never quotes them from memory or from a reference.

---

## 2. HOW IT WORKS

### Core Behavior

`bash scripts/status.sh` prints one line per area, each starting with `ok` or `FAIL`. The areas are the app and its version, whether `muesli-cli info` reports the database, the meeting count with the unfiled count and SQLite's `quick_check`, the recordings, the folder tree with a count per folder, the templates with the default and the summary backend, the custom vocabulary and the privacy settings. It exits 0 only when no line reads `FAIL`.

### Read-Only Access

The database opens with `mode=ro`, so the check cannot disturb a running Muesli. From `config.json` it reads a fixed list of named settings and nothing else, so no key reaches the output. The check takes well under a second.

### Edge Cases

A missing recording, a failed `quick_check`, a missing template or a privacy setting that is on each produce a `FAIL` line and exit 1. The session reports that line first and stops before changing anything.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `scripts/status.sh` | Script | Runs every check and sets the exit status |
| `references/system-map.md` | Shared | Where the app, the CLI and the data live |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/operations/status-check.md` | Manual playbook | Runs the check and compares the reply with its output |
| `manual-testing-playbook/safety/config-secrets.md` | Manual playbook | Confirms the settings summary shows no key |

---

## 4. SOURCE METADATA

- Group: Operations
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `operations/library-status-check.md`

Related references:
- [meeting-recaps.md](meeting-recaps.md) - the recap that reads the same library
- [open-action-items.md](open-action-items.md) - the action-item roll-up
