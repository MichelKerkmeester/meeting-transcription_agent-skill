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

Without `--output` the words come back in `data.words` and nothing is written. With `--output` the command writes the exact bytes to a temporary file `.muesli-export-<id>.tmp` in the target's folder, flushes it to the disk and moves it to the target only when nothing is there, so an interrupted export leaves no partial file at the path and a file that appeared meanwhile is kept. The temporary file is removed on every path. A volume without the exclusive move, such as SMB or exFAT, gets the file linked into place, and a volume without hard links as well gets the target created only when nothing is there, which still never replaces a file. The file is created with mode 0666 before the umask, as a portable file to share.

Every refusal is `invalid_input` with exit 4:

- A path that is taken, a link that points nowhere included, fails with "A file already exists at <path>, and export never replaces one."
- A path that is a folder fails with "<path> is a folder, and export writes a file." and a fix that names a file path inside it, such as `<path>/dictionary.json`.
- An `--output` that ends in a slash fails with "<path>/ names a folder, and export writes a file.", instead of writing a file named like the folder.
- A folder that is missing, is a file or cannot be written, a file name longer than the volume allows (255 bytes) and a full path of 1024 bytes or more fail with "<name> could not be written: <reason>", such as "No such file or directory", "Not a directory", "Permission denied" or "File name too long", and the fix "Pass --output with a path in a folder this user can write."

`--dry-run` checks the path and writes nothing, and it refuses each of these outputs with the same message the real run gives. A stored `custom_words` value that does not decode refuses `--output`, dry run or not, with the message and fix every write gives, because the file would hold the built-in default as if it were the dictionary. Without `--output` such a dictionary still returns the default words, flagged by `dictionaryState` `undecodable` and the warning. The payload carries `count`, `dryRun`, `outputPath`, `written`, `words`, `dictionaryState` and `usesBuiltInDefault`. A dictionary with no `custom_words` key exports the built-in default, and `meta.warnings` says so. A call the parser refuses exits 4, as `dictionary list` describes.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 1281: DictionaryExportCommand declares the command, its output option and the dry run flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 922: export encodes the words, refuses an existing file and writes or returns them |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 989: writeNewFile writes a temporary file and moves it into place only when no file is there |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 1032: takenTarget refuses a taken path and names a folder as one |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 1045: folderProblem finds the missing, wrong or unwritable folder a dry run refuses |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 437: DictionaryPortableRow is one entry of the portable file, with the same keys and no id |
| `native/muesli-native/sources/muesli-core/custom-word-dictionary.swift` | Shared | line 115: encode builds the portable array the screen exports |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-write-tests.swift` | Automated test | `DictionaryCLIWriteTests` checks that export returns the screen's portable array, writes its exact bytes to a new file through a temporary file it removes, links or creates the file on a volume without the exclusive move, never overwrites a file, takes the longest file name the volume allows, refuses a folder, an output ending in a slash and an unreadable dictionary, and that a dry run refuses a missing, wrong or unwritable folder, a dangling link, a name over the volume's limit and a path too long, as the real run does |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-export.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-import.md](dictionary-import.md) - Reads the file this command writes
- [dictionary-import-export.md](../dictionary/dictionary-import-export.md) - Import and export in the app
