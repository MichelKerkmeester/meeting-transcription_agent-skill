---
title: "Try the dictionary on a text"
description: "The dictionary apply command runs the dictionary over a text or a meeting transcript, line by line as the app does, and lists each replacement. It saves nothing."
trigger_phrases:
  - "try the dictionary on a text"
  - "muesli-cli dictionary apply"
  - "what would the dictionary replace"
  - "test custom words on a transcript"
version: 1.0.0.0
---

# Try the dictionary on a text (muesli-cli dictionary apply)

## 1. OVERVIEW

The dictionary apply command runs the dictionary over a text or a meeting transcript, line by line as the app does, and lists each replacement. It saves nothing.

An agent uses it to see what a new word or threshold would change before it proposes a write, or to check a past meeting against the dictionary. It writes neither config.json nor the meeting, so it needs no yes.

---

## 2. HOW IT WORKS

The caller passes exactly one of `--text`, `--stdin` and `--meeting <id>`, and may pass `--only-changed`. None, or more than one, fails with `invalid_input`. `--stdin` reads standard input as UTF-8. `--meeting` reads the stored transcript through the store call `meetings get` uses, without the schema upgrade that command runs first, because the upgrade is a write. A missing database fails with `database_unavailable` and an unknown meeting with `not_found`.

`MeetingTranscriptDictionary.applyReporting` is the line rule the app runs on a meeting transcript. Each line keeps its timestamp, its speaker label and its line break, and only the text after the label passes through `CustomWordMatcher.applyReporting`. Each match becomes a row with `line` (counted from 1), `heard`, `entry`, `entryID`, `written`, `similarity`, `kind` (`exact` or `fuzzy`) and `changesText`. A match that writes the words it heard is listed with `changesText: false` and changes no line, and `--only-changed` leaves it out.

The payload carries `source`, `meetingID`, `onlyChanged`, `lineCount`, `changedLineCount`, `replacements`, the replaced `text`, `dictionaryState` and `usesBuiltInDefault`. The words come from config.json as `dictionary list` reads them.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 847: DictionaryApplyCommand declares the command, its text, stdin and meeting sources and the only changed flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 267: applySource takes exactly one source |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 283: apply runs the line rule over the text and builds the payload |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 321: meetingTranscript reads a stored transcript without the schema upgrade |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 57: DictionaryApplyRow is one replacement with its line |
| `native/muesli-native/sources/muesli-core/meeting-transcript-dictionary.swift` | Shared | line 106: applyReporting keeps each timestamp and speaker label and records each match with its line |
| `native/muesli-native/sources/muesli-core/meeting-transcript-dictionary.swift` | Shared | line 90: splitSpeakerPrefix finds the timestamp and speaker label of a line |
| `native/muesli-native/sources/muesli-core/custom-word-matcher.swift` | Shared | line 113: applyReporting replaces words and reports each match in reading order |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-apply-report-tests.swift` | Automated test | `DictionaryApplyReportTests` checks that the reporting matcher gives the text of apply, the kept timestamps and labels with each line number, a match that changes no line, the three sources, `--only-changed`, and that no file or meeting changes |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-apply.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [meeting-custom-words.md](../dictionary/meeting-custom-words.md) - The dictionary in meeting transcripts
- [word-matching.md](../dictionary/word-matching.md) - How a word is matched
