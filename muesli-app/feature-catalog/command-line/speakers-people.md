---
title: "List people for speaker naming"
description: "The speakers people command lists the people of the meeting library with their person id, their display name and the count of their confirmed voice samples."
trigger_phrases:
  - "list people for speaker naming"
  - "muesli-cli speakers people"
  - "find a person id"
  - "people with voice samples"
version: 1.0.0.0
---

# List people for speaker naming (muesli-cli speakers people)

## 1. OVERVIEW

The speakers people command lists the people of the meeting library with their person id, their display name and the count of their confirmed voice samples.

An agent runs it before a speaker write to find the id that `speakers assign`, `rename`, `accept` and `reject` take with `--person`. The command is read-only and writes nothing.

---

## 2. HOW IT WORKS

`muesli-cli speakers people` takes `--query` and `--limit`. `--limit` defaults to 50, and `SpeakerCLI.people` refuses a value outside 1 to 100 with `invalid_input` and "--limit must be between 1 and 100." `--query` keeps the people whose name starts with the given letters, and a query with no letter or digit returns no row.

The command calls `ensureDatabaseAvailable` and then `searchMeetingPeople`, which returns the people who take part in at least one meeting that is not deleted, sorted by name without regard to case. `peopleWithVoices` supplies the count of confirmed voice samples per person, and a person with none prints 0. The global `--db-path` or `--support-dir` option selects the database. A failure of the store read exits 6 with `database_error`. Every refusal prints the JSON failure envelope on stdout with `ok` `false`: the `--limit` refusal exits 4, no database at the path exits 5 with `database_unavailable`, and a call the parser refuses exits 4 with `invalid_input` and the fix "Run `muesli-cli spec` for valid usage.". The envelope's `command` reads `muesli-cli speakers people`, and the message never repeats a `--query` value or an address.

Each `SpeakerPersonRow` carries `personID`, `displayName`, `identifierOnly` and `voiceSamples`. When the stored name of a person is only an address or a phone number, `displayName` is left out and `identifierOnly` is `true`, so the row never prints the address or the number, and the id still selects that person. A row carries no address field, no voice print and no vector.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Handler | line 990: SpeakersPeopleCommand declares the command with its query and limit options and emits the rows |
| `native/muesli-native/sources/muesli-cli/speakers-command.swift` | Shared | line 85: people checks the limit, reads the people and their sample counts and builds each `SpeakerPersonRow` |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 2033: searchMeetingPeople reads the people who take part in a meeting that is not deleted |
| `native/muesli-native/sources/muesli-core/speaker-identity-store.swift` | Shared | line 1107: peopleWithVoices counts the confirmed voice samples of each person |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-cli-read-tests.swift` | Automated test | `SpeakerCLIReadTests` checks the sample count, that a person named by an address prints no name and no `@`, the query filter and the refused limits 0 and 101 |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/speakers-people.md`
- Origin: fork-added (cli-speaker-assignment)

Related references:
- [speakers-show.md](speakers-show.md) - Shows the speaker labels of one meeting
- [speakers-assign.md](speakers-assign.md) - Names a speaker label with a person from this list
- [people-page.md](../meetings-library/people-page.md) - The People page of the app
