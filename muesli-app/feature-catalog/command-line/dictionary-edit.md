---
title: "Edit dictionary words"
description: "The dictionary edit command changes the replacement, threshold, tags or text of one or more dictionary words in config.json and keeps their ids and added dates."
trigger_phrases:
  - "edit dictionary words"
  - "muesli-cli dictionary edit"
  - "rename a custom word"
  - "change a dictionary threshold"
version: 1.0.0.0
---

# Edit dictionary words (muesli-cli dictionary edit)

## 1. OVERVIEW

The dictionary edit command changes the replacement, threshold, tags or text of one or more dictionary words in config.json and keeps their ids and added dates.

An agent runs it with `--dry-run` first and runs the write only on the operator's yes for that change. The write is the one `dictionary add` describes: a dated backup, a swap only of an unchanged file, the notice to the running app and a read back.

---

## 2. HOW IT WORKS

The caller passes one or more words or ids, at least one of `--replacement`, `--clear-replacement`, `--threshold`, `--add-tag`, `--remove-tag` and `--rename`, and may pass `--dry-run`. Each word is found as `dictionary show` finds it, and an unknown one fails with `not_found` and exit 3. No change flag fails with `invalid_input` and "Nothing to change was given.", and so do `--replacement` with `--clear-replacement`, and `--rename` with more than one word. The words are counted after they are found, so one word named by its text and by its id is one word and `--rename` takes it. Each refusal exits with its own code, and a call the parser refuses exits 4, as `dictionary list` describes.

`DictionaryCLI.editing` applies the flags to each word found. `--rename` trims the new text and refuses a blank text, and a text another word already has by its key fails with `invalid_input` and names that word. `--replacement` stores a trimmed text, and a blank one stores none. `--clear-replacement` removes the replacement. `--threshold` takes a whole percent from 70 to 95 and refuses a value outside it. `--add-tag` goes through the Dictionary screen's tag menu edit, so the tag takes the spelling the dictionary already uses. `--remove-tag` spells the tag the way `--add-tag` stores it, trimmed with each run of spaces made one, and removes it with case ignored, so `"  ORCHARD  "` removes `orchard`. A blank `--add-tag` or `--remove-tag` fails with `invalid_input` and "A tag cannot be blank.", and nothing is written. Both repeat.

The payload is that of every dictionary write. `updated` holds each changed word with its `before` and `after`. An edit that changes nothing, such as the removal of a tag the word lacks, writes nothing, and `meta.warnings` says "This changes no word, so nothing was written."

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 1202: DictionaryEditCommand declares the command, its change options and the dry run flag |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 791: WordEdit holds the requested changes and tells an empty edit |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 806: editing refuses the conflicting flags, renames one word and applies the replacement, threshold and tags |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 491: commit writes the change with a backup and checks it stayed |
| `native/muesli-native/sources/muesli-core/dictionary-browser.swift` | Shared | line 213: DictionaryEdits adds and removes tags as the screen's tag menu does |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-write-tests.swift` | Automated test | `DictionaryCLIWriteTests` checks the replacement, threshold and tag edits of one and many words with their ids and dates kept, a rename, a rename of one word named by text and by id, a `--remove-tag` typed with other case and runs of spaces, an unknown id with `not_found` and nothing written, and the refused rename of two words, rename onto another word, empty edit, both replacement flags and blank `--add-tag` and `--remove-tag` |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-edit.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-add.md](dictionary-add.md) - The write every dictionary change shares
- [dictionary-show.md](dictionary-show.md) - Finds a word the same way
- [dictionary-tags.md](../dictionary/dictionary-tags.md) - Tags as the app shows them
