---
title: "Show the speakers of a meeting"
description: "The speakers show command lists the speaker labels of one meeting with the applied name, the suggestions and how sure each one is, and the people ruled out."
trigger_phrases:
  - "show the speakers of a meeting"
  - "muesli-cli speakers show"
  - "speaker labels of a meeting"
  - "speaker suggestions with confidence"
version: 1.0.0.0
---

# Show the speakers of a meeting (muesli-cli speakers show)

## 1. OVERVIEW

The speakers show command lists the speaker labels of one meeting with the applied name, the suggestions and how sure each one is, and the people ruled out.

An agent reads it before it names, clears, accepts or rejects a label, and again after a write to check the result. The command is read-only and writes nothing.

---

## 2. HOW IT WORKS

`muesli-cli speakers show <meeting-id>` takes one meeting ID. An unknown ID fails with `not_found` and "No meeting exists with id ...", and the fix names `muesli-cli meetings list`. A failure of the store read exits 6 with `database_error`. Every refusal prints the JSON failure envelope on stdout with `ok` `false`: an unknown ID exits 3, no database at the path exits 5 with `database_unavailable`, and a call the parser refuses, such as one without a meeting ID, exits 4 with `invalid_input` and the fix "Run `muesli-cli spec` for valid usage.". The envelope's `command` reads `muesli-cli speakers show` and never repeats the arguments, and `meta.dbPath` is the database path the call resolved. The command reads the speaker keys of the config file in the support directory through `SpeakerIdentitySettings.load`, and a missing file or key keeps the app's default for that value. No other key of the file is read.

`SpeakerRoster.build` lists a label when the transcript shows it or a stored voice print or name carries it, and leaves out the reserved labels that stand for a channel or a group. The labels sort in natural order, so `Speaker 2` comes before `Speaker 10`. The route of a label is the route of its applied name, else of a print or a suggestion, else `microphone` for a `Local speaker` label and `system` for any other.

Each `SpeakerLabelRow` carries `label`, `route`, `lineCount`, the applied `personID` and `name`, `nameIsIdentifier`, `source` (`user` or `voice`), `locked`, `hasVoiceprint`, `voiceSampleConfirmed`, `suggestions` and `rejected`. A suggestion carries `personID`, `name`, `identifierOnly`, `score`, `confidence` and `batchID`, and a rejected person carries `personID`, `name` and `identifierOnly`. `SpeakerShowPayload` adds the `meetingID` and the `title`.

`SpeakerRoster.confidence` reads `high` at or above the automatic floor, `medium` at or above the suggest floor and `low` below it. The floors are the config keys `speaker_auto_name_similarity` and `speaker_suggest_similarity`. A name that is only an address or a number is left out of the JSON, and so is any other field with no value. The output holds no vector, no voice print, no address and no audio path.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 1009: SpeakersShowCommand declares the command and its meeting ID argument and emits the payload |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 34: SpeakerLabelRow maps one roster label to the printed fields |
| `native/muesli-native/sources/muesli-core/speaker-roster.swift` | Shared | line 54: build lists the labels of the meeting with their names, suggestions and rejections |
| `native/muesli-native/sources/muesli-core/speaker-roster.swift` | Shared | line 121: confidence turns a score into `high`, `medium` or `low` by the two floors |
| `native/muesli-native/sources/muesli-core/speaker-identity-settings.swift` | Shared | line 27: load reads only the named speaker keys of the config file |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-roster-tests.swift` | Automated test | `SpeakerRosterTests` checks the labels and line counts, the reserved labels left out, an applied name with its source and lock, the confidence at and around each floor and a rejected person |
| `native/muesli-native/tests/muesli-tests/speaker-cli-read-tests.swift` | Automated test | `SpeakerCLIReadTests` checks the floors read from the config file, that no vector, address or audio path is printed, and the missing meeting and the missing database |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-show.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-people.md](speakers-people.md) - Lists the people a label can take
- [speakers-assign.md](speakers-assign.md) - Names a label that has no name yet
- [speaker-name-suggestions.md](../meetings-library/speaker-name-suggestions.md) - The suggestions as the app shows them
