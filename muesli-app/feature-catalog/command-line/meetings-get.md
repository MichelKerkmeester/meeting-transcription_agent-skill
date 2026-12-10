---
title: "Get a meeting"
description: "The meetings get command returns one stored meeting as JSON, with the raw transcript, the formatted notes and the audio and recording paths."
trigger_phrases:
  - "get a meeting"
  - "muesli-cli meetings get"
  - "meeting transcript json"
  - "read one meeting record"
version: 1.0.0.0
---

# Get a meeting (muesli-cli meetings get)

## 1. OVERVIEW

The meetings get command returns one stored meeting as JSON, with the raw transcript, the formatted notes and the audio and recording paths.

A caller runs it with an id from `meetings list` to read the detail payload of that meeting.

---

## 2. HOW IT WORKS

`muesli-cli meetings get <id>` builds a `CLIContext` and calls `ensureDatabaseAvailable`. When the database file is missing the command fails with a database unavailable error instead of an empty result.

The command reads the meeting through `withMigration` and `meeting(id:)`, then prints a `MeetingDetailPayload` in the success envelope. The payload holds `rawTranscript`, `formattedNotes`, `wordCount`, `status`, `folderID`, `calendarEventID`, `micAudioPath`, `systemAudioPath`, `savedRecordingPath`, `visualContext` and the applied template fields, including `selectedTemplatePrompt`.

`MeetingDetailPayload` fills `rawTranscript` through `SpeakerNameLayer.resolve` with the names the command reads through `speakerDisplayNames`. `data.rawTranscript` shows an applied name on the label at the start of a line. A name that is empty or is only an address or a phone number is left out.

When no live meeting has that id the command fails with a not found error. The `fix` text points the caller at `muesli-cli meetings list`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Handler | line 559: MeetingsGetCommand takes the id, reads the applied speaker names and emits the detail payload |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Shared | line 278: MeetingDetailPayload maps a MeetingRecord to the response fields and resolves the transcript through the applied speaker names |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 1681: meeting returns one meeting that is not deleted |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-cli-tests.swift` | Automated test | `meetingPayloadIncludesTemplateMetadata` checks that `MeetingDetailPayload` carries `selectedTemplatePrompt` |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/meetings-get.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [meetings-list.md](meetings-list.md) - Lists the ids this command accepts
- [meetings-search.md](meetings-search.md) - Finds a meeting by word
- [speaker-names-in-outputs.md](../meetings-library/speaker-names-in-outputs.md) - The full story of the applied names in exports and command output
