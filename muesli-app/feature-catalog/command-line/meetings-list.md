---
title: "List meetings"
description: "The meetings list command prints recent meetings with the id, title, start time, duration, word count, folder, status and applied template."
trigger_phrases:
  - "list meetings"
  - "muesli-cli meetings list"
  - "recent meetings command"
  - "meeting ids for the cli"
version: 1.0.0.0
---

# List meetings (muesli-cli meetings list)

## 1. OVERVIEW

The meetings list command prints recent meetings with the id, title, start time, duration, word count, folder, status and applied template.

A caller uses it to find the id that `meetings get` and `meetings update-notes` need.

---

## 2. HOW IT WORKS

`muesli-cli meetings list` builds a `CLIContext` from the global options. `--limit` defaults to 10 and must be greater than zero. `--folder-id` narrows the result to one folder and the folders below it.

When the database file is absent the command still succeeds. It prints an empty list and the warning "No muesli database exists at the resolved path."

Otherwise it runs `recentMeetings(limit:folderID:)` inside `withMigration` and maps each `MeetingRecord` to a `MeetingListRow`. The store skips deleted meetings and orders rows by start time, newest first. A row also carries `manualNotes`, `notesState` and the applied template as `selectedTemplateID`, `selectedTemplateName` and `selectedTemplateKind`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 549: MeetingsListCommand declares the options and emits the rows |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Shared | line 239: MeetingListRow shapes one meeting for the envelope |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 1587: recentMeetings reads live meeting rows ordered by start time |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-cli-tests.swift` | Automated test | `meetingPayloadIncludesTemplateMetadata` checks that `MeetingListRow` carries the applied template fields |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/meetings-list.md`
- Origin: upstream

Related references:
- [meetings-get.md](meetings-get.md) - Returns one full meeting record
- [meetings-search.md](meetings-search.md) - Searches meetings by word
