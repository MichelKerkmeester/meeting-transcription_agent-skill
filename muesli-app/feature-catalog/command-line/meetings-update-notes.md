---
title: "Update meeting notes"
description: "The meetings update-notes command replaces the stored notes of one meeting with text supplied on standard input or in a file."
trigger_phrases:
  - "update meeting notes"
  - "muesli-cli meetings update-notes"
  - "replace meeting notes"
  - "meeting notes from a file"
version: 1.0.0.0
---

# Update meeting notes (muesli-cli meetings update-notes)

## 1. OVERVIEW

The meetings update-notes command replaces the stored notes of one meeting with text supplied on standard input or in a file.

An agent or a script uses it when it already holds the full notes body for an existing meeting. The command updates `formatted_notes` and leaves the title, transcript and manual notes untouched.

---

## 2. HOW IT WORKS

The caller passes the meeting ID as an argument and supplies the new body with `--stdin` or `--file`. `validate()` accepts exactly one of the two options and rejects a call that uses both or neither with "Use exactly one of --stdin or --file."

Before the write, the command calls `ensureDatabaseAvailable` and reads the meeting by ID. An unknown ID fails with `not_found` and "No meeting exists with id ...". The global `--db-path` or `--support-dir` option selects the database.

`--stdin` reads all of standard input and decodes it as UTF8. `--file` reads the path as UTF8. The command trims the body only to test it. A body of whitespace alone fails with "Meeting notes cannot be empty." Otherwise `updateMeetingNotes` stores the body as given, `postDataDidChange` posts the data-change notification and the success envelope carries a fresh `MeetingDetailPayload`.

The command reads the meeting's applied speaker names and the fresh payload resolves `rawTranscript` through `SpeakerNameLayer.resolve`. The response reports the same names as `meetings get`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 650: MeetingsUpdateNotesCommand declares the command, its ID argument and its notes source options and emits a fresh payload with the meeting's applied speaker names |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 3924: updateMeetingNotes writes `formatted_notes` for the meeting row |
| `native/muesli-native/sources/muesli-core/muesli-paths.swift` | Shared | line 21: postDataDidChange posts the local data-change notification after the write |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-store-tests.swift` | Automated test | Checks that `updateMeetingNotes` changes `formattedNotes` and keeps the meeting title |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/meetings-update-notes.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [meetings-get.md](meetings-get.md) - Reads a full meeting record by ID
- [meetings-search.md](meetings-search.md) - Searches meeting words from the command line
- [speaker-names-in-outputs.md](../meetings-library/speaker-names-in-outputs.md) - The full story of the applied names in exports and command output
