---
title: "Export the dictionary"
description: "The dictionary export command writes the dictionary as the Dictionary screen's portable JSON file to a new path, or returns its words, and never changes config.json."
trigger_phrases:
  - "export the dictionary"
  - "muesli-cli dictionary export"
  - "portable dictionary file"
  - "copy custom words to another Mac"
version: 1.0.0.0
---

# Export the dictionary (muesli-cli dictionary export)

## 1. OVERVIEW

The dictionary export command writes the dictionary as the Dictionary screen's portable JSON file to a new path, or returns its words, and never changes config.json.

An agent uses it to keep a copy of the words or move them to another Mac, where `dictionary import` reads the file. It needs no yes, because it never changes config.json and never replaces a file.

---

## 2. HOW IT WORKS

`muesli-cli dictionary export` may take `--output <new-file>` and `--dry-run`. `CustomWordDictionaryCodec.encode` builds the screen's portable array: each word with `word`, `replacement`, `matching_threshold`, `added_at` and `tags`, without the ids, sorted keys and a line break at the end.

Without `--output` the words come back in `data.words` and nothing is written. With `--output` a path that already holds a file fails with `invalid_input`, and the command writes the exact bytes to the new file and never over an existing one. With `--dry-run` it checks the path and writes nothing. The payload carries `count`, `dryRun`, `outputPath`, `written`, `words`, `dictionaryState` and `usesBuiltInDefault`. A dictionary that holds the built-in default exports that default, and `meta.warnings` says so.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 972: DictionaryExportCommand declares the command, its output option and the dry run flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 750: export encodes the words, refuses an existing file and writes or returns them |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 388: DictionaryPortableRow is one entry of the portable file, with the same keys and no id |
| `native/muesli-native/sources/muesli-core/custom-word-dictionary.swift` | Shared | line 115: encode builds the portable array the screen exports |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-write-tests.swift` | Automated test | `DictionaryCLIWriteTests` checks that export returns the screen's portable array, writes its exact bytes to a new file and never overwrites one |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-export.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-import.md](dictionary-import.md) - Reads the file this command writes
- [dictionary-import-export.md](../dictionary/dictionary-import-export.md) - Import and export in the app
