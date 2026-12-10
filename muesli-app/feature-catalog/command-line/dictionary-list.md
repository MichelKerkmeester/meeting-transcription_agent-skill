---
title: "List the dictionary words"
description: "The dictionary list command lists the words of the Muesli dictionary with the Dictionary screen's search, filters and sort, the shown and total counts and the tag counts."
trigger_phrases:
  - "list the dictionary words"
  - "muesli-cli dictionary list"
  - "custom words from the command line"
  - "filter the dictionary"
version: 1.0.0.0
---

# List the dictionary words (muesli-cli dictionary list)

## 1. OVERVIEW

The dictionary list command lists the words of the Muesli dictionary with the Dictionary screen's search, filters and sort, the shown and total counts and the tag counts.

An agent reads it to see what the dictionary holds before it adds, edits or removes a word, and again after a write to check the result. The command is read-only and writes nothing.

---

## 2. HOW IT WORKS

`muesli-cli dictionary list` takes `--query`, `--tag` or `--untagged`, `--replacement with|plain`, `--threshold strict|standard|loose`, `--sort newest|oldest|az|za` and `--limit`. `DictionaryCLI.query` turns the flags into the Dictionary screen's `DictionaryQuery`, with `newest` as the default sort. A value outside its choices fails with `invalid_input` and the list of choices, and so do `--tag` with `--untagged` and a `--limit` below 1. `--query` matches the text or the replacement of a word with case and accents ignored. `strict`, `standard` and `loose` mean a threshold above, at or below 85 percent. `--tag` is spelled the way `dictionary edit` stores a tag, trimmed with each run of spaces made one, and matched with case ignored, so `"  LANTERN "` names `lantern`. A blank `--tag` fails with `invalid_input` and "A tag cannot be blank." instead of matching no word and dropping the filter. A `--tag` no word carries is dropped, as the screen drops it, and `meta.warnings` says so.

The command reads only the `custom_words` key of `<support-dir>/config.json` through `DictionaryConfigFile.read`. A missing file fails with `not_found` and exit 3, and the fix names `--support-dir`. `DictionaryBrowser.visible` filters and sorts the words the way the screen does, and `--limit` cuts the list after that. `shown` counts every matching word, `total` counts every word, `countLabel` is the screen's label, such as `3 of 12 words`, and `tagCounts` counts each tag over every word.

Each word carries `id`, `word`, `replacement`, `thresholdPercent`, `tags` and `addedAt`, and a field with no value is left out of the JSON. `dictionaryState` reads `stored`, `absentKey` or `undecodable`. With no `custom_words` key, or a value that does not decode, the list holds Muesli's built-in default (the one word `muesli`), `usesBuiltInDefault` is `true` and `meta.warnings` explains it. No other key of config.json is read or printed, and a read leaves config.json byte for byte as it was and adds no file to its folder.

`main()` in `muesli-cli.swift` runs every `dictionary` command itself, so each refusal leaves the process with its own exit code: `not_found` 3, `invalid_input` 4, `database_error` 6, `config_changed` 7 and `config_overwritten` 8, never 1. A call the parser refuses, such as an unknown flag, a missing argument or a value of the wrong type, fails with `invalid_input`, exit 4 and the fix "Run `muesli-cli spec` for valid usage." instead of the parser's usage exit 64. `--help` prints the help with exit 0.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Handler | line 1113: DictionaryListCommand declares the command, its filter, sort and limit options and emits the payload |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 184: query maps each flag onto the Dictionary screen's query and refuses a value outside its choices |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 223: list filters, sorts and limits the words and builds the counts and the tag counts |
| `native/muesli-native/sources/muesli-cli/dictionary-command.swift` | Shared | line 136: warnings explains a list that holds the built-in default |
| `native/muesli-native/sources/muesli-core/dictionary-browser.swift` | Shared | line 165: visible applies the screen's filters and order |
| `native/muesli-native/sources/muesli-core/dictionary-browser.swift` | Shared | line 198: countLabel builds the screen's count label |
| `native/muesli-native/sources/muesli-core/dictionary-config-file.swift` | Shared | line 125: read reads the dictionary of config.json and tells a stored list from the built-in default |
| `native/muesli-native/sources/muesli-core/dictionary-browser.swift` | Shared | line 192: canonicalTag trims a tag and makes each run of spaces one, as edit stores it |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Shared | line 382: main runs the dictionary commands itself, so each refusal exits with its own code |
| `native/muesli-native/sources/muesli-cli/muesli-cli.swift` | Shared | line 406: exit turns a dictionary call the parser refuses into `invalid_input` with exit 4 |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-cli-read-tests.swift` | Automated test | `DictionaryCLIReadTests` checks each filter and sort flag against the screen's query, the counts and the tag counts, a `--tag` typed with other case and runs of spaces, a refused blank `--tag`, an empty stored list, the built-in default, a refused flag value, a missing config.json, that no other config key is printed in any error, fix or warning, and that a read leaves config.json byte for byte as it was |
| `native/muesli-native/tests/muesli-tests/dictionary-browser-tests.swift` | Automated test | Checks the search, the filters, the sort order and the count labels the command shares with the screen |

---

## 4. SOURCE METADATA

- Group: Command line
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `command-line/dictionary-list.md`
- Origin: fork-added (cli-dictionary)

Related references:
- [dictionary-show.md](dictionary-show.md) - Shows one word by id or text
- [dictionary-search-sort.md](../dictionary/dictionary-search-sort.md) - The search, sort and filters as the app shows them
