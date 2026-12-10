---
title: "Remove dictionary words"
description: "The dictionary remove command removes one or more words, found by id or text, from the dictionary in config.json."
trigger_phrases:
  - "remove dictionary words"
  - "muesli-cli dictionary remove"
  - "delete a custom word"
  - "remove a word from the dictionary"
version: 1.0.0.0
---

# Remove dictionary words (muesli-cli dictionary remove)

## 1. OVERVIEW

The dictionary remove command removes one or more words, found by id or text, from the dictionary in config.json.

An agent runs it with `--dry-run` first and runs the write only on the operator's yes for that change. The dated backup it makes holds the removed words, and `dictionary add` or a restored backup puts them back.

---

## 2. HOW IT WORKS

The caller passes one or more words or ids and may pass `--dry-run`. `DictionaryCLI.removing` finds each one as `dictionary show` finds it. No word fails with `invalid_input`, and an unknown word or id fails with `not_found` and exit 3, with nothing written. The words found leave the list through the same edit as the Dictionary screen's delete.

The write is the one `dictionary add` describes: a dated backup, a swap only of an unchanged file, the notice to the running app and a read back, with `config_changed`, exit 7, and `config_overwritten`, exit 8, as its two refusals. While Muesli runs, the check after the write also confirms that each removed word is gone, and a removal the app saved over twice fails with `config_overwritten`. `removed` holds the removed words, and `before` and `after` hold the whole list. Each refusal exits with its own code, and a call the parser refuses exits 4, as `dictionary list` describes.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 1237: DictionaryRemoveCommand declares the command, its word or id arguments and the dry run flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 872: removing finds each word and drops it from the list |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 491: commit writes the change with a backup and checks it stayed |
| `native/muesli-native/sources/muesli-core/dictionary-browser.swift` | Shared | line 235: removing drops the chosen ids, as the screen's delete does |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-write-tests.swift` | Automated test | `DictionaryCLIWriteTests` checks that remove takes one or many words by id or text, that an unknown word is `not_found` with nothing written, that a dry run leaves the file as it was and that a removal a running Muesli saves over twice fails with `config_overwritten` and exit 8 |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-remove.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-add.md](dictionary-add.md) - The write every dictionary change shares
- [dictionary-bulk-actions.md](../dictionary/dictionary-bulk-actions.md) - Deleting words in the app
