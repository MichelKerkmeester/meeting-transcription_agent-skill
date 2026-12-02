---
title: "Improving one meeting"
description: "Check a recorded meeting, get a corrected reading of its audio, compare models, name speakers on evidence and review the summary, without editing the stored transcript."
trigger_phrases:
  - "improve a meeting"
  - "label speakers"
  - "review the summary"
version: 1.0.0.0
---

# Improving one meeting

## 1. OVERVIEW

Check a recorded meeting, get a corrected reading of its audio, compare models, name speakers on evidence and review the summary, without editing the stored transcript.

---

## 2. HOW IT WORKS

`references/improving-meetings.md` holds five workflows. The check reads notes state, speaker labels, doubled lines, vocabulary misses and summary hedges. A reading copy transcribes the saved recording with the exported dictionary into `$TMPDIR`. A model comparison runs candidates on a clip. Speaker names go into the summary only where the transcript ties a line to a person. The summary review saves the original, writes through `update-notes` and reads it back.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `references/improving-meetings.md` | Shared | The five workflows |
| `scripts/vocabulary.py` | Script | Exports the dictionary the reading copy uses |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/improvement/label-speakers.md` | Manual playbook | IMP-002 |

---

## 4. SOURCE METADATA

- Group: Improvement
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `improvement/meeting-improvement.md`
