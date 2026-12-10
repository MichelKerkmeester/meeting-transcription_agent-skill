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

The caller passes exactly one of `--text`, `--stdin` and `--meeting <id>`, and may pass `--only-changed`. None, or more than one, fails with `invalid_input`. `--stdin` reads standard input as UTF-8, and bytes that are not valid UTF-8 fail with `invalid_input`, the message "Standard input is not valid UTF-8 text, so it was not read." and a fix to convert the text with `iconv -t UTF-8`, instead of being matched as replacement characters. For `--text` and `--stdin` one leading byte order mark is dropped, so line 1 keeps its timestamp and speaker label, and CRLF and lone CR line breaks are read as LF, so each line keeps its number and its label. `--meeting` reads the stored transcript through the store call `meetings get` uses, without the schema upgrade that command runs first, because the upgrade is a write, and takes the transcript as the app reads it, with its line breaks unchanged. A missing database fails with `database_unavailable`, exit 5, a file that is not a Muesli library with `database_error`, exit 6, and an unknown meeting with `not_found`, exit 3. A call the parser refuses exits 4, as `dictionary list` describes.

`MeetingTranscriptDictionary.applyReporting` is the line rule the app runs on a meeting transcript. Each line keeps its timestamp, its speaker label and its line break, and only the text after the label passes through `CustomWordMatcher.applyReporting`. Each match becomes a row with `line` (counted from 1), `heard`, `entry`, `entryID`, `written`, `similarity`, `kind` (`exact` or `fuzzy`) and `changesText`. A match that writes the words it heard is listed with `changesText: false` and changes no line, and `--only-changed` leaves it out.

The payload carries `source`, `meetingID`, `onlyChanged`, `lineCount`, `changedLineCount`, `replacements`, the replaced `text`, `dictionaryState` and `usesBuiltInDefault`. `lineCount` counts lines as an editor does: one line break at the end closes the last line and starts no other, so the text of `echo x` is one line, and each replacement's `line` stays within the count. The words come from config.json as `dictionary list` reads them.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 1156: DictionaryApplyCommand declares the command, its text, stdin and meeting sources and the only changed flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 282: applySource takes exactly one source |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 298: apply runs the line rule over the text and builds the payload |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 347: typedText drops a leading byte order mark and reads CRLF and CR as LF |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 362: lineCount counts the lines as an editor does |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 370: meetingTranscript reads a stored transcript without the schema upgrade |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 58: DictionaryApplyRow is one replacement with its line |
| `native/muesli-native/sources/muesli-core/meeting-transcript-dictionary.swift` | Shared | line 106: applyReporting keeps each timestamp and speaker label and records each match with its line |
| `native/muesli-native/sources/muesli-core/meeting-transcript-dictionary.swift` | Shared | line 90: splitSpeakerPrefix finds the timestamp and speaker label of a line |
| `native/muesli-native/sources/muesli-core/custom-word-matcher.swift` | Shared | line 113: applyReporting replaces words and reports each match in reading order |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-apply-report-tests.swift` | Automated test | `DictionaryApplyReportTests` checks that the reporting matcher gives the text of apply, the kept timestamps and labels with each line number, a match that changes no line, the three sources, `--only-changed`, a line break at the end, CRLF and CR line breaks, a leading byte order mark, refused standard input that is not UTF-8, a file that is not a library with `database_error` and exit 6, and that no file or meeting changes |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-apply.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [meeting-custom-words.md](../dictionary/meeting-custom-words.md) - The dictionary in meeting transcripts
- [word-matching.md](../dictionary/word-matching.md) - How a word is matched
