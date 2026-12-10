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

`muesli-cli dictionary show <word-or-id>` takes one argument. `DictionaryCLI.resolve` takes the id first. Otherwise it compares the text by the key the dictionary import merges on, with case and runs of spaces ignored, so `caivex` finds `Caivex`. An unknown id or text fails with `not_found` and exit 3, and the fix names `dictionary list --query`. Two stored words with the same key fail with `invalid_input` and both ids, so the caller picks one. A blank argument fails with `invalid_input`.

The payload carries `word` with `id`, `word`, `replacement`, `thresholdPercent`, `tags` and `addedAt`, and `dictionaryState` and `usesBuiltInDefault` as `dictionary list` gives them. The command reads only the `custom_words` key of config.json, and a missing file fails with `not_found`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 829: DictionaryShowCommand declares the command and its word or id argument and emits the payload |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 239: show reads the dictionary and builds the payload of one word |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 150: resolve finds a word by id or by its text and refuses a text two words share |
| `native/muesli-native/sources/muesli-core/custom-word-dictionary.swift` | Shared | line 235: normalizedWordKey ignores case and runs of spaces, as the import does |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-read-tests.swift` | Automated test | `DictionaryCLIReadTests` checks a word found by id and by text, an unknown word with `not_found` and exit 3 and a text two stored words share refused with both ids |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-show.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-list.md](dictionary-list.md) - Lists the words and their ids
- [dictionary-edit.md](dictionary-edit.md) - Changes a word found the same way
