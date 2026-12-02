---
title: "Templates and vocabulary"
description: "The Barter meeting templates and the custom vocabulary that shape what Muesli writes, kept with a snapshot for restoring after a reset."
trigger_phrases:
  - "templates and vocabulary"
  - "barter meeting template"
  - "custom words"
  - "muesli keeps writing the wrong name"
version: 1.0.0.0
---

# Templates and vocabulary

## 1. OVERVIEW

The Barter meeting templates and the custom vocabulary that shape what Muesli writes, kept with a snapshot for restoring after a reset.

The templates decide the sections of every new summary. The vocabulary corrects names and product terms that Muesli mishears in transcripts.

---

## 2. HOW IT WORKS

### Templates

`config.json` holds two custom templates. Barter Meeting is the default. Barter Daily serves the stand-ups. `references/templates-and-vocabulary.md` lists their ids and sections. `status.sh` fails when either is missing and prints which template is the default.

### Vocabulary

Muesli applies `custom_words` after transcription: an exact match first, then Jaro-Winkler similarity at each entry's threshold. An entry with a replacement turns a mishearing into the right word, such as "Michelle" into Michel. Names use a strict threshold so they do not swallow ordinary words. A new entry is added only for a mishearing seen in real transcripts. The app applies custom words to dictation and CLI transcription, not to meeting transcripts (upstream issue #414), so a meeting gets them through a reading copy or a summary review.

### Changing Either

A template or vocabulary change edits `config.json`, so it waits until Muesli is closed and the file is backed up. The session then updates `assets/config-snapshot/`, which holds both without any key. After a reset, the session restores both from that snapshot.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `references/templates-and-vocabulary.md` | Shared | Template ids, sections and the vocabulary rules |
| `assets/config-snapshot/meeting-templates.json` | Shared | The two Barter templates |
| `assets/config-snapshot/custom-words.json` | Shared | The custom vocabulary |
| `scripts/status.sh` | Script | Checks the templates are present and reports the default and the vocabulary |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `manual-testing-playbook/notes-and-templates/vocabulary-fix.md` | Manual playbook | Handles a mishearing that is already covered without adding a duplicate |

---

## 4. SOURCE METADATA

- Group: Notes and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `notes-and-templates/templates-and-vocabulary.md`

Related references:
- [notes-editing.md](notes-editing.md) - how the notes those templates produce are changed
