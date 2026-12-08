---
title: "List skills"
description: "The skills list command prints the built-in history tasks and the meeting templates that a caller can run over local history."
trigger_phrases:
  - "list skills"
  - "muesli-cli skills list"
  - "list meeting templates"
  - "discover history tasks"
version: 1.0.0.0
---

# List skills (muesli-cli skills list)

## 1. OVERVIEW

The skills list command prints the built-in history tasks and the meeting templates that a caller can run over local history.

A caller uses it to find the identifier that `muesli-cli skills get` expects.

---

## 2. HOW IT WORKS

`muesli-cli skills list` prints one row per entry with `id`, `version`, `title`, `summary` and `requiresQuery`. `requiresQuery` is true only for the project brief task.

The rows come from `MuesliHistoryTask.catalog`, which holds the built-in tasks plus one row for each meeting template. A template row takes the id `template-` followed by the template id. Its summary is the template category, or "Meeting template" when the template has no category.

`skillCatalog` reads `config.json` in the support directory for `custom_meeting_templates`. A missing file yields the built-in catalog alone. A file that cannot be decoded raises a database error with the message "Could not read skill preferences:". The envelope carries no database path.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/history-command.swift` | Handler | line 111: SkillsList declares the command and the preference lookup |
| `native/muesli-native/sources/muesli-core/muesli-history-skill.swift` | Shared | Declares the built-in tasks and builds the catalog that adds the meeting templates |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-history-skill-tests.swift` | Automated test | Checks the task catalog and that the spec payload lists the skills commands |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/skills-list.md`
- Origin: upstream

Related references:
- [skills-get.md](skills-get.md) - Reads the instructions of one skill
- [history-sample.md](history-sample.md) - Samples an interval across the selected sources
