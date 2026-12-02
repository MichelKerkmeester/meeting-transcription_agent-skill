---
title: "Vocabulary review"
description: "Counts where misheard names still appear across meetings and turns new ones into proposed custom words, with the app's real reach stated."
trigger_phrases:
  - "vocabulary review"
  - "mishearing scan"
  - "custom words not working"
version: 1.0.0.0
---

# Vocabulary review

## 1. OVERVIEW

Counts where misheard names still appear across meetings and turns new ones into proposed custom words, with the app's real reach stated.

---

## 2. HOW IT WORKS

`scripts/vocabulary.py scan` opens the library read-only and counts each custom word's misheard form, plus any `--term` candidate, per meeting in transcripts and summaries. `export` writes the key-free dictionary. `references/templates-and-vocabulary.md` §5 sorts the hits: covered entries still in meetings because the app skips them, new mishearings to propose, and spellings that may be real people to ask about.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `scripts/vocabulary.py` | Script | Export and scan |
| `references/templates-and-vocabulary.md` | Shared | Scope of custom words and the review |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/improvement/vocabulary-review.md` | Manual playbook | IMP-003 |

---

## 4. SOURCE METADATA

- Group: Improvement
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `improvement/vocabulary-review.md`
