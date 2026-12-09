---
title: "Import and export the dictionary"
description: "The Dictionary screen imports custom words from a JSON file and exports them back to a portable JSON file."
trigger_phrases:
  - "import and export the dictionary"
  - "import dictionary"
  - "export dictionary"
  - "dictionary json file"
version: 1.0.0.0
---

# Import and export the dictionary

## 1. OVERVIEW

The Dictionary screen imports custom words from a JSON file and exports them back to a portable JSON file.

The header of the "Dictionary" screen shows "Import" and "Export" beside "Add new". You use them to save the word list as a file and to load one back. In this fork, an import reports how many matching thresholds it adjusted and why a file cannot be read.

---

## 2. HOW IT WORKS

Press "Import" in the header of the "Dictionary" screen. The open panel is titled "Import muesli Dictionary", accepts a JSON file and returns one URL. The app reads the file in a detached task, merges the entries into `customWords` and saves the config. The "Export" button opens a save panel titled "Export muesli Dictionary" with `muesli-dictionary.json` as the file name. While an operation runs, both buttons are disabled.

The decoder accepts a portable JSON array of entries or an app config object with a `custom_words` array. The exported file is a pretty-printed array of portable entries that can carry `word`, `replacement`, `matching_threshold`, `added_at` and `tags`, and it leaves out app identifiers. A merge keeps the stored identifier of an updated entry and adds a new one for a new entry. An omitted replacement keeps the stored replacement, an empty replacement clears it and imported tags join the stored tags. The result counts added, updated and skipped entries.

When the work ends, an alert titled "Dictionary" shows one message. A successful import reports the counts of new and updated entries, plus skipped entries when some were skipped. If nothing changed, the message is "All dictionary entries were already present." or, for an empty file, "The selected dictionary did not contain any entries." A save that fails says the entries stay active until Muesli quits. When the save worked and the decoder moved thresholds into the 70% to 95% range, the message also gives how many it adjusted. A file that `CustomWordDictionaryCodec` cannot parse reports "The file is not valid JSON." or "The file is not a valid muesli dictionary."

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictionary-file-operations.swift` | Handler | line 7: DictionaryFileOperation declares the importing and exporting states |
| `native/muesli-native/sources/muesli-core/custom-word-dictionary.swift` | Shared | line 15: CustomWordDictionaryCodec decodes, merges and encodes the portable dictionary |
| `native/muesli-native/sources/muesli-native-app/dictionary-view.swift` | Handler | line 182: importDictionary opens the open panel and starts the import |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | line 278: dictionaryFileOperation stores the running file operation |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-file-operations-tests.swift` | Automated test | Checks import merging, export content, reported thresholds and a failed save |
| `native/muesli-native/tests/muesli-tests/custom-word-dictionary-tests.swift` | Automated test | Checks the portable array, the config shape and merge rules |

---

## 4. SOURCE METADATA

- Group: Dictionary
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictionary/dictionary-import-export.md`
- Origin: fork-changed (dictionary-threshold-and-import-diagnostics)

Related references:
- [dictionary-screen.md](dictionary-screen.md) - The Dictionary screen
- [dictionary-bulk-actions.md](dictionary-bulk-actions.md) - Dictionary bulk actions
