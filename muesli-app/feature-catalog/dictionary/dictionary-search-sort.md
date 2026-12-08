---
title: "Dictionary search, sort and filters"
description: "The Dictionary screen narrows the word list with search text, replacement, threshold and tag, then sorts it by date or letters."
trigger_phrases:
  - "dictionary search, sort and filters"
  - "search dictionary"
  - "sort dictionary"
  - "filter words by tag"
version: 1.0.0.0
---

# Dictionary search, sort and filters

## 1. OVERVIEW

The Dictionary screen narrows the word list with search text, replacement, threshold and tag, then sorts it by date or letters.

The controls sit in a bar above the word list and leave the stored words unchanged. In this fork, the screen adds search, sort, replacement and threshold filters, tag filters and a live word count.

---

## 2. HOW IT WORKS

Once the dictionary holds a word, a bar appears above the list. It holds a search field with the placeholder "Search words and replacements", a "Sort" picker and pickers for replacement, threshold and tag. Search folds case and diacritics and matches the word or the replacement text. A blank search matches every word.

The replacement picker offers "All words", "With replacement" and "Plain words". The threshold picker offers "Any threshold", "Strict, above 85%", "Default, 85%" and "Loose, below 85%" and compares each entry with `defaultThresholdPercent`. The tag picker offers "All tags", "Untagged" and each tag with its count. The bar shows a word count from `countLabel` and, while any filter is active, a "Clear filters" button.

The sort picker offers "Recently added", "Oldest first", "A to Z" and "Z to A". Date sorts treat an entry without an added date as the oldest. The oldest-first sort keeps the stored order for equal dates, and the newest-first sort is its exact reverse. Letter sorts ignore case and diacritics. Clearing the filters keeps the sort. A tag that no longer exists falls back to all tags, and an empty result shows "No words match" with a "Clear filters" button. The query lives in `DictionaryBrowserState`, so it survives leaving the screen.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictionary-browser.swift` | Shared | line 69: DictionaryQuery holds the search text, sort and filters |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser.swift` | Shared | line 99: DictionaryBrowser applies matching and sorting to the words |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | line 42: DictionaryBrowserBar draws the search field, sort picker and filters |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | line 17: DictionaryBrowserState keeps the query in shared state |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | line 308: DictionaryFilterEmptyState shows "No words match" |
| `native/muesli-native/sources/muesli-native-app/dictionary-view.swift` | Handler | line 86: shownWords applies the query to the word list |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-browser-tests.swift` | Automated test | Checks search, sort order, each filter, combined filters and clearing |

---

## 4. SOURCE METADATA

- Group: Dictionary
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictionary/dictionary-search-sort.md`
- Origin: fork-added (dictionary-sort-filter-tags)

Related references:
- [dictionary-tags.md](dictionary-tags.md) - Dictionary tags
- [dictionary-screen.md](dictionary-screen.md) - The Dictionary screen
