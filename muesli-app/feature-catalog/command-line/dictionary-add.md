---
title: "Add dictionary words"
description: "The dictionary add command adds one or more words to the dictionary in config.json, safe while Muesli runs, with a dated backup and a check that the words stayed."
trigger_phrases:
  - "add dictionary words"
  - "muesli-cli dictionary add"
  - "add a custom word from the command line"
  - "write the dictionary while Muesli runs"
version: 1.0.0.0
---

# Add dictionary words (muesli-cli dictionary add)

## 1. OVERVIEW

The dictionary add command adds one or more words to the dictionary in config.json, safe while Muesli runs, with a dated backup and a check that the words stayed.

An agent runs it with `--dry-run` first, shows the operator the change and runs the write only on the operator's yes for that change. The running app takes the new words in, so its next save of any setting keeps them.

---

## 2. HOW IT WORKS

### The change

The caller passes one or more words and may pass `--replacement`, `--threshold`, `--tag` (repeatable) and `--dry-run`. `DictionaryCLI.adding` trims each word and refuses a blank one with `invalid_input`. A word whose key, with case and runs of spaces ignored, an existing word already has fails with `invalid_input`, names the stored word and its id, and the fix names `dictionary edit <id>`. The same word given twice in one call is refused the same way. `--threshold` takes a whole percent from 70 to 95 and defaults to 85, and a value outside that range is refused with `invalid_input`, never clamped. A blank replacement is stored as none. Each tag takes the spelling the dictionary already uses, so `client` joins an existing `Client`. Each new word gets a new id and the time of the command as its added date.

### The write

`DictionaryCLI.commit` reads config.json and refuses every write with `invalid_input` when the stored dictionary does not decode, until a backup is restored. A change that leaves the words as they are writes nothing, and `meta.warnings` says so. With `--dry-run` the command builds the new file through the same checks as a write and prints the change, and writes nothing and makes no backup.

`DictionaryConfigFile.write` changes only the bytes of the `custom_words` value, and every other key keeps its exact bytes. It checks that the new file decodes and that no other key changed. It first saves the file as it was to `config-backup-<yyyy-MM-dd-HHmmss>.json` beside config.json, with mode 0600 and a `-2` or `-3` suffix when two writes share a second, and never overwrites a backup. It then replaces config.json atomically with mode 0600, but only when the file still holds the bytes that were read. When another writer changed it in between, nothing is written, the backup goes and the command fails with `config_changed` and exit 7, and the fix is to run it again.

After the swap the command posts `com.muesli.dictionaryChanged`. The running app's `DictionaryExternalChangeRelay` reads the dictionary of the file and applies it the way a Dictionary screen edit does, so the app's next save carries the new words. With Muesli closed the command reads the file back at once. With Muesli running it waits 1.5 seconds and reads it again. On a miss it applies the change to the file as the app left it and writes once more, with a second backup and `retried: true`. A second miss fails with `config_overwritten` and exit 8, the message names the first backup and the fix is "Close Muesli, then run the command again."

### The payload

The payload carries `action`, `dryRun`, `changed`, `written`, `configPath`, `backupPath`, `retryBackupPath`, `muesliRunning`, `noticePosted`, `retried`, `verified`, `added`, `updated`, `removed`, `before`, `after`, `importSummary`, `dictionaryState` and `usesBuiltInDefault`, and a field with no value is left out of the JSON. `verified` is `true` only when the file was read back holding `after`. With no `custom_words` key the first write stores Muesli's built-in default (the word `muesli`) with the change. To restore, copy a `config-backup-*.json` over config.json while Muesli is closed, then reopen Muesli.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 869: DictionaryAddCommand declares the command, its replacement, threshold and tag options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 588: adding trims each word and refuses a blank word, a word already present and a threshold outside the range |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 572: canonicalTags spells each tag as the dictionary already spells it |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 441: commit runs the dry run or the write, posts the notice, checks the file after a running app had time to react and retries once |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 365: DictionaryWritePayload holds the fields every dictionary write prints |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Shared | line 84: CLIError gives `config_changed` exit 7 and `config_overwritten` exit 8 |
| `native/muesli-native/sources/muesli-core/dictionary-config-file.swift` | Shared | line 156: threshold refuses a percent outside 70 to 95 instead of clamping it |
| `native/muesli-native/sources/muesli-core/dictionary-config-file.swift` | Shared | line 220: write makes the dated backup, swaps the file only when it is unchanged and reads it back |
| `native/muesli-native/sources/muesli-core/dictionary-config-file.swift` | Shared | line 167: render replaces the bytes of custom_words only and checks the result decodes |
| `native/muesli-native/sources/muesli-core/muesli-paths.swift` | Shared | line 31: postAcrossProcesses posts the notice the running app relays |
| `native/muesli-native/sources/muesli-native-app/dictionary-external-change-relay.swift` | Shared | line 11: DictionaryExternalChangeRelay takes the words the command wrote into the running app's copy |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-write-tests.swift` | Automated test | `DictionaryCLIWriteTests` checks the backup, the notice and the read back of an add, many words in one write, the dry run, the refused words and thresholds, the wait and the retry while Muesli runs, `config_overwritten` and `config_changed`, the built-in default, a restored backup and that no other config key is printed |
| `native/muesli-native/tests/muesli-tests/dictionary-config-file-tests.swift` | Automated test | `DictionaryConfigFileTests` checks that only the dictionary bytes change, the mode 0600 of the file and the backup, backups in one second, a file changed before the swap, a result that does not decode and the refused threshold |
| `native/muesli-native/tests/muesli-tests/dictionary-external-change-tests.swift` | Automated test | `DictionaryExternalChangeTests` checks that the relay keeps a word the command wrote through the app's next save, ignores a file it cannot read and makes no save for a notice with no new words |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-add.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-edit.md](dictionary-edit.md) - Changes a word already in the dictionary
- [dictionary-remove.md](dictionary-remove.md) - Removes words, the undo of this command
- [dictionary-screen.md](../dictionary/dictionary-screen.md) - Adding a word in the app
