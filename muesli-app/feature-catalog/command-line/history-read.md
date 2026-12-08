---
title: "Read a history record"
description: "The history read command returns one current text record from a selected history source together with the revision that identifies it."
trigger_phrases:
  - "read a history record"
  - "muesli-cli history read"
  - "read a dictation record"
  - "read a saved history source"
version: 1.0.0.0
---

# Read a history record (muesli-cli history read)

## 1. OVERVIEW

The history read command returns one current text record from a selected history source together with the revision that identifies it.

A caller uses it to confirm the current text of a sampled record before quoting it, because the revision shows whether the record changed since the sample.

---

## 2. HOW IT WORKS

`muesli-cli history read` takes a source name and a record id. The accepted names are `dictations`, `commands`, `quill`, `cotypist`, `chat` and `vidshots`. A request for `meetings` is refused with the message "Choose dictations, commands, quill, cotypist, chat or vidshots."

`MuesliHistoryReader` opens the database read-only and its `read` method returns `kind`, `id`, `parentID`, `date`, `title`, `text`, `revision` and `textIsTruncated`. The text stops at 16_000 bytes and `textIsTruncated` marks a shortened body. `revision` is a SHA256 digest of the record fields.

A chat record needs completed turns with current dependencies, and a chat turn that lists file dependencies or file attachments is also refused. A record that is missing, deleted or no longer current raises a not-found error with the message "Source is missing, deleted, or no longer valid."

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/history-command.swift` | Handler | line 64: HistoryRead declares the kind and id arguments and the rejection of meeting reads |
| `native/muesli-native/sources/muesli-core/muesli-history-reader.swift` | Shared | Reads one record read-only, builds its revision and validates chat turns |
| `native/muesli-native/sources/muesli-core/muesli-history-kind.swift` | Shared | Declares the accepted source names |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/time-turner-recap-source-tests.swift` | Automated test | Reads dictation records through the reader and checks the returned source |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/history-read.md`
- Origin: upstream

Related references:
- [history-sample.md](history-sample.md) - Samples an interval across the selected sources
- [dictations-get.md](dictations-get.md) - Gets one dictation
