---
title: "Show a dictionary word"
description: "The dictionary show command prints one word of the Muesli dictionary, found by its id or by its text."
trigger_phrases:
  - "show a dictionary word"
  - "muesli-cli dictionary show"
  - "find a custom word by id"
  - "look up a dictionary word"
version: 1.0.0.0
---

# Show a dictionary word (muesli-cli dictionary show)

## 1. OVERVIEW

The dictionary show command prints one word of the Muesli dictionary, found by its id or by its text.

An agent reads it to check one word before it edits or removes it. The command is read-only and writes nothing.

---

## 2. HOW IT WORKS

`muesli-cli dictionary show <word-or-id>` takes one argument. `DictionaryCLI.resolve` takes the id first. Otherwise it compares the text by the key the dictionary import merges on, with case and runs of spaces ignored, so `caivex` finds `Caivex`. An id matches with case ignored. An unknown id or text fails with `not_found` and exit 3, and the fix reads "Run `muesli-cli dictionary list` to see every word with its id, or `muesli-cli dictionary list --query <text>` to find a word by its text.", because `--query` matches text and never an id. Two stored words with the same key fail with `invalid_input` and both ids, so the caller picks one. A blank argument fails with `invalid_input`. Each refusal exits with its own code, and a call the parser refuses exits 4, as `dictionary list` describes.

The payload carries `word` with `id`, `word`, `replacement`, `thresholdPercent`, `tags` and `addedAt`, and `dictionaryState` and `usesBuiltInDefault` as `dictionary list` gives them. The command reads only the `custom_words` key of config.json, and a missing file fails with `not_found`.

When the stored `custom_words` value does not decode, the words searched are the built-in default. A word the default holds, `muesli`, is shown with `dictionaryState` `undecodable` and the warning. Any other word fails with `invalid_input` and exit 4, the message "The dictionary stored in config.json cannot be read, so Muesli shows its built-in default instead." and the fix to restore a backup, as every write is refused, because `not_found` would say the word was never added.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 1138: DictionaryShowCommand declares the command and its word or id argument and emits the payload |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 247: show reads the dictionary and builds the payload of one word |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 151: resolve finds a word by id or by its text and refuses a text two words share |
| `native/muesli-native/sources/muesli-core/custom-word-dictionary.swift` | Shared | line 235: normalizedWordKey ignores case and runs of spaces, as the import does |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-read-tests.swift` | Automated test | `DictionaryCLIReadTests` checks a word found by id, by an id in upper case and by text, an unknown word with `not_found`, exit 3 and the fix naming both list commands, a text two stored words share refused with both ids, and a dictionary that does not decode refusing a word the default lacks while it still shows a default word |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-show.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-list.md](dictionary-list.md) - Lists the words and their ids
- [dictionary-edit.md](dictionary-edit.md) - Changes a word found the same way
