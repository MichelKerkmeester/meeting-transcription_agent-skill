---
title: "List dictations"
description: "The dictations list command returns recent dictations as JSON rows with their ID, timestamp, duration, word count and app context."
trigger_phrases:
  - "list dictations"
  - "muesli-cli dictations list"
  - "recent dictations"
  - "dictation history"
version: 1.0.0.0
---

# List dictations (muesli-cli dictations list)

## 1. OVERVIEW

The dictations list command returns recent dictations as JSON rows with their ID, timestamp, duration, word count and app context.

A caller reads it to find a dictation ID before a detailed read. The rows carry no transcript text.

---

## 2. HOW IT WORKS

The `list` subcommand takes `--limit`, which defaults to 10. A value of zero or less fails with "--limit must be greater than zero." When no database exists at the resolved path, the command returns an empty `data` array with the warning "No muesli database exists at the resolved path." and reads no dictation rows.

Otherwise `recentDictations` selects non-deleted rows ordered by `timestamp` and `id` descending. `DictationListRow` keeps `id`, `timestamp`, `durationSeconds`, `wordCount` and `appContext`. It drops `rawText`, `source` and the target app fields.

The global `--db-path` and `--support-dir` options choose the database. `MUESLI_DB_PATH` and `MUESLI_SUPPORT_DIR` do the same when the options are absent.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 735: DictationsListCommand declares the subcommand, the limit option and the response rows |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 1198: recentDictations reads the most recent dictation records |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-cli-tests.swift` | Automated test | Checks that `DictationListRow` omits target app metadata from the encoded payload |
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Exercises `recentDictations` ordering, limits and origin filters |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictations-list.md`
- Origin: upstream

Related references:
- [dictations-get.md](dictations-get.md) - Reads one dictation with its raw text
- [meetings-list.md](meetings-list.md) - Lists recent meetings from the command line
