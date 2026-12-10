---
title: "Import a dictionary file"
description: "The dictionary import command merges a portable dictionary file or a Muesli config.json into the dictionary in config.json, as the Dictionary screen's import does, and counts what it added, updated, skipped and adjusted."
trigger_phrases:
  - "import a dictionary file"
  - "muesli-cli dictionary import"
  - "merge custom words from a file"
  - "import words from another Mac"
version: 1.0.0.0
---

# Import a dictionary file (muesli-cli dictionary import)

## 1. OVERVIEW

The dictionary import command merges a portable dictionary file or a Muesli config.json into the dictionary in config.json, as the Dictionary screen's import does, and counts what it added, updated, skipped and adjusted.

An agent runs it with `--dry-run` first to read the counts and the change, and runs the write only on the operator's yes for that change.

---

## 2. HOW IT WORKS

The caller passes one file and may pass `--dry-run`. A path that holds no file fails with `not_found` and exit 3. `CustomWordDictionaryCodec.decodeReportingAdjustments` takes a JSON array of words, as the screen exports it, or a Muesli config.json and its `custom_words`. A file in neither shape, or with an entry of the wrong type, fails with `invalid_input` and names the file.

`CustomWordDictionaryCodec.merge` merges the words the way the screen's import does, by the word's key with case and runs of spaces ignored. A word already present keeps its id and added date, takes the new threshold, adds the new tags and keeps its replacement when the file has none. A new word gets a new id. A blank word, and a word the merge would leave as it is, count as skipped. A threshold outside 70 to 95 is clamped into the range, as the screen does, and counted.

The write is the one `dictionary add` describes: a dated backup, a swap only of an unchanged file, the notice to the running app and a read back. `importSummary` carries `file`, `addedCount`, `updatedCount`, `skippedCount` and `adjustedThresholdCount`, and a dry run carries it too. When a running Muesli saved over the first write and the command merges the file again into the list the app left, `importSummary` holds the counts of that second merge, the one written. An import that changes nothing writes nothing, and `meta.warnings` says "This changes no word, so nothing was written." Each refusal exits with its own code, and a call the parser refuses exits 4, as `dictionary list` describes.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 1258: DictionaryImportCommand declares the command, its file argument and the dry run flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 901: importing reads the file, refuses a missing or unreadable one and merges it with its counts |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 403: DictionaryImportSummary holds the file and the four counts |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 491: commit writes the merged list with a backup and checks it stayed |
| `native/muesli-native/sources/muesli-core/custom-word-dictionary.swift` | Shared | line 64: decodeReportingAdjustments reads either file shape and counts the thresholds outside the range |
| `native/muesli-native/sources/muesli-core/custom-word-dictionary.swift` | Shared | line 126: merge merges by the word's key and counts added, updated and skipped words |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-write-tests.swift` | Automated test | `DictionaryCLIWriteTests` checks the merge of a portable file and of an app config file with their counts, the clamp of a threshold below and above the range, that a retried import reports the counts of the merge it wrote the second time, and that a dry run of import leaves the file as it was |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-import.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-export.md](dictionary-export.md) - Writes the file this command reads
- [dictionary-import-export.md](../dictionary/dictionary-import-export.md) - Import and export in the app
