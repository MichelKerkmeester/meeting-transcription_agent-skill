---
title: "CLI capability reference"
description: "Every muesli-cli command, transcription model and dictionary format, with this setup's verdict for each."
trigger_phrases:
  - "cli capability reference"
  - "what can muesli-cli do"
  - "muesli transcription models"
version: 1.0.0.0
---

# CLI capability reference

## 1. OVERVIEW

Every muesli-cli command, transcription model and dictionary format, with this setup's verdict for each.

---

## 2. HOW IT WORKS

`references/cli-capabilities.md` lists all 20 commands the installed `muesli-cli spec` prints, the JSON envelope and error fields, the 24 models `transcribe --help` names and both dictionary formats. Each command is allowed, ask first or off by decision: `--save-meeting`, `--summarize` and `model-terms --accept` wait for the operator, and the Time Turner and captures commands never run. The installed `spec` outranks the file.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `references/cli-capabilities.md` | Shared | The CLI contract and verdicts |
| `references/system-map.md` | Shared | Everyday commands and the pointer |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/improvement/best-model.md` | Manual playbook | IMP-001 |

---

## 4. SOURCE METADATA

- Group: Improvement
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `improvement/cli-capabilities.md`
