---
title: "Dictionary tags"
description: "Tags group dictionary words, appear beside each word and filter the word list."
trigger_phrases:
  - "dictionary tags"
  - "add a tag to a word"
  - "filter words by tag"
  - "edit tags"
version: 1.0.0.0
---

# Dictionary tags

## 1. OVERVIEW

Tags group dictionary words, appear beside each word and filter the word list.

A word can carry several tags. The tag column opens an editor for one word and the bar narrows the list to one tag. In this fork, the word list gains a "Tags" column, a tag editor and a tag filter.

---

## 2. HOW IT WORKS

The word list has a "Tags" column. Each row shows its first tags as chips and a "+N" marker when more tags exist. Pressing the cell opens a popover whose help text is "Edit tags".

The editor lists the tags on the word and gives each one a remove button whose help text is "Remove tag" followed by the tag. The "New tag" field adds a tag on submit. "Existing tags" lists tags used on other words so a tag can be reused.

Adding trims whitespace and drops duplicates that differ only by case. `normalizedTags` performs that cleanup for every tag a word receives. When the tag already exists in a different case, `canonicalTag` reuses that spelling. The bar's tag picker offers "All tags", "Untagged" and each tag with its count from `tagCounts`. Choosing a tag narrows the list to the words that carry it.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | line 172: DictionaryTagsCell shows the chips and opens the tag editor |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | line 225: DictionaryTagEditor adds and removes tags on one word |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | line 30: addTag writes a tag to the selected words through the controller |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser.swift` | Shared | line 164: tagCounts spells each tag once and counts its words |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser.swift` | Shared | line 186: canonicalTag reuses an existing tag spelling |
| `native/muesli-native/sources/muesli-core/custom-word-metadata.swift` | Shared | line 7: normalizedTags cleans and deduplicates tags |
| `native/muesli-native/sources/muesli-native-app/dictionary-view.swift` | Handler | line 519: DictionaryWordEditorRow places the tag cell in each row |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-browser-tests.swift` | Automated test | Checks tag counts, case-insensitive matching and spelling reuse in tag edits |

---

## 4. SOURCE METADATA

- Group: Dictionary
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictionary/dictionary-tags.md`
- Origin: fork-added (dictionary-sort-filter-tags)

Related references:
- [dictionary-search-sort.md](dictionary-search-sort.md) - Dictionary search, sort and filters
- [dictionary-bulk-actions.md](dictionary-bulk-actions.md) - Dictionary bulk actions
