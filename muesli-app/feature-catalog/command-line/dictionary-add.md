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

The caller passes one or more words and may pass `--replacement`, `--threshold`, `--tag` (repeatable) and `--dry-run`. `DictionaryCLI.adding` trims each word and refuses a blank one with `invalid_input`. A word whose key, with case and runs of spaces ignored, an existing word already has fails with `invalid_input`, names the stored word and its id, and the fix names `dictionary edit <id>`. When the list is Muesli's built-in default, whose word gets a new id on every read, the fix names the word in single quotes instead, such as `muesli-cli dictionary edit 'muesli'`, so it can be pasted as printed. The same word given twice in one call is refused the same way. `--threshold` takes a whole percent from 70 to 95 and defaults to 85, and a value outside that range is refused with `invalid_input`, never clamped. A blank replacement is stored as none. Each tag takes the spelling the dictionary already uses, so `client` joins an existing `Client`. Each new word gets a new id and the time of the command as its added date.

### The write

`DictionaryCLI.commit` reads config.json and refuses every write with `invalid_input` when the stored dictionary does not decode, until a backup is restored. A change that leaves the words as they are writes nothing, makes no backup, posts no notice, and `meta.warnings` says "This changes no word, so nothing was written." With `--dry-run` the command builds the new file through the same checks as a write and prints the change, and writes nothing and makes no backup.

`DictionaryConfigFile.write` changes only the bytes of the `custom_words` value, and every other key keeps its exact bytes. It checks that the new file decodes and that no other key changed. It first saves the file as it was to `config-backup-<yyyy-MM-dd-HHmmss>.json` beside config.json, with mode 0600 and a `-2` or `-3` suffix when two writes share a second, and never overwrites a backup. It then replaces config.json atomically with mode 0600, but only when the file still holds the bytes that were read. When another writer changed it in between, nothing is written, the backup goes and the command fails with `config_changed` and exit 7, and the fix is to run it again.

After the swap the command posts `com.muesli.dictionaryChanged` for immediate delivery, because AppKit holds back a notice for an inactive app, and Muesli sits in the menu bar, inactive while the command runs in Terminal. The running app's `DictionaryExternalChangeRelay` reads the dictionary of the file and applies it the way a Dictionary screen edit does, so the app's next save carries the new words. When the app starts, the relay also reads the file once, so a write that landed between the app's first read and the relay's start is taken in too. That check compares the words without their ids, so a stored word without an id, which gets a new id on every read, never makes the app save at launch.

With Muesli closed the command reads the file back at once. With Muesli running it waits 1.5 seconds and reads it again. On a miss, or a file it cannot read back, it applies the change to the file as the app left it and writes once more, with a second backup and `retried: true`. A second miss fails with `config_overwritten` and exit 8. The message names the first backup and the file Muesli left before the second write, in the folder that holds them, which is the folder of the file config.json points to when config.json is a link. The fix is "Close Muesli, then run the command again."

Every other failure after the first write landed keeps its own code and fix, and its message starts with "This change was written to config.json once and then not found in it when the file was checked." and names the first backup and its folder, so the caller knows the file may hold neither the old list nor the change. It then names the step that failed: config.json could not be read back to write the change again, the change was refused when applied to the file as it is now, or the second write failed, which also names the backup that write made. The cause keeps its own words after that, so a second write refused with `config_changed`, exit 7, still ends in "nothing was written", which is true of the second write alone. A file that cannot be read back after the second write is not reported as a Muesli save: the message says the change was written twice and the file could not be read back to check it, names both backups and gives the cause, such as a missing file, a dictionary that does not decode, or a file that changed or could not be read for a moment while the change was checked.

### The payload

The payload carries `action`, `dryRun`, `changed`, `written`, `configPath`, `backupPath`, `retryBackupPath`, `muesliRunning`, `noticePosted`, `retried`, `verified`, `added`, `updated`, `removed`, `before`, `after`, `importSummary`, `dictionaryState` and `usesBuiltInDefault`, and a field with no value is left out of the JSON. `verified` is `true` only when the file was read back holding `after`. After a confirmed write `dictionaryState` is `stored` and `usesBuiltInDefault` is `false`, because the file now stores the list, while a dry run and a change that writes nothing report the state they read. With no `custom_words` key the first write stores Muesli's built-in default (the word `muesli`) with the change, and `meta.warnings` says "config.json had no custom_words, so this change was made to Muesli's built-in default words, and the result is now stored in config.json." Each refusal exits with its own code, and a call the parser refuses exits 4, as `dictionary list` describes. To restore, copy a `config-backup-*.json` over config.json while Muesli is closed, then reopen Muesli.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 1178: DictionaryAddCommand declares the command, its replacement, threshold and tag options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 745: adding trims each word and refuses a blank word, a word already present and a threshold outside the range |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 723: canonicalTags spells each tag as the dictionary already spells it |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 491: commit runs the dry run or the write, posts the notice, checks the file after a running app had time to react and retries once |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 414: DictionaryWritePayload holds the fields every dictionary write prints |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Shared | line 84: CLIError gives `config_changed` exit 7 and `config_overwritten` exit 8 |
| `native/muesli-native/sources/muesli-core/dictionary-config-file.swift` | Shared | line 156: threshold refuses a percent outside 70 to 95 instead of clamping it |
| `native/muesli-native/sources/muesli-core/dictionary-config-file.swift` | Shared | line 220: write makes the dated backup, swaps the file only when it is unchanged and reads it back |
| `native/muesli-native/sources/muesli-core/dictionary-config-file.swift` | Shared | line 167: render replaces the bytes of custom_words only and checks the result decodes |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 618: afterFirstWrite says the first write landed and names each backup on every later failure |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 610: storedNotes says a write over a file without custom_words stored the built-in default with the change |
| `native/muesli-native/sources/muesli-core/muesli-paths.swift` | Shared | line 40: postAcrossProcesses posts the notice the running app relays, for immediate delivery |
| `native/muesli-native/sources/muesli-native-app/dictionary-external-change-relay.swift` | Shared | line 11: DictionaryExternalChangeRelay takes the words the command wrote into the running app's copy, and reads the file once when it starts |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-write-tests.swift` | Automated test | `DictionaryCLIWriteTests` checks the backup, the notice and the read back of an add, many words in one write, the dry run, the refused words and thresholds, the wait and the retry while Muesli runs, `config_overwritten` with both backups and the folder of a linked config.json, `config_changed`, each failure after the first write naming its backups, the built-in default and the fix that names its word, the state after a confirmed write, the note of a change that writes nothing, a restored backup and that no other config key is printed |
| `native/muesli-native/tests/muesli-tests/dictionary-config-file-tests.swift` | Automated test | `DictionaryConfigFileTests` checks that only the dictionary bytes change, the mode 0600 of the file and the backup, a backup made before the swap, backups in one second, a file changed before the swap, a file holding custom_words twice, a result that does not decode and the refused threshold |
| `native/muesli-native/tests/muesli-tests/dictionary-external-change-tests.swift` | Automated test | `DictionaryExternalChangeTests` checks that the notice is posted for immediate delivery, that the relay keeps a word the command wrote through the app's next save, reads the file once when it starts with ids ignored, ignores a file it cannot read and makes no save for a notice with no new words |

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
