---
title: "Dictionary bulk actions"
description: "The Dictionary screen selects many words, adds a tag to them or deletes them in one step."
trigger_phrases:
  - "dictionary bulk actions"
  - "select all words"
  - "delete selected words"
  - "add tag to selection"
version: 1.0.0.0
---

# Dictionary bulk actions

## 1. OVERVIEW

The Dictionary screen selects many words, adds a tag to them or deletes them in one step.

Every word row has a checkbox and the header has one for the whole list. A bar reports the selection and holds the actions. In this fork, the word list gains row checkboxes, a select all control, a selection bar and a delete confirmation.

---

## 2. HOW IT WORKS

Every word row has a checkbox. The header checkbox carries the label "Select all shown words" and selects or clears all visible words. Bulk actions apply only to words the current filters show, so a word hidden by a filter leaves the selection that the actions use.

When at least one word is selected, the bar shows how many and offers "Add tag", "Delete" and "Clear selection". "Add tag" opens the tag editor and applies the entered tag to the whole selection. "Clear selection" empties it.

The "Delete" button opens a confirmation dialog. `deleteTitle` gives the dialog a title that matches the number of selected words. The message says the words leave the dictionary and suggests exporting first. Confirming removes the selected words from `customWords` and clears the selection. `DictionaryEdits` holds the tag, tag removal and delete edits that the controller applies.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictionary-browser.swift` | Shared | line 207: DictionaryEdits applies tag additions, tag removals and deletions to a set of words |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser.swift` | Shared | line 197: effectiveSelection limits the selection to the visible words |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser.swift` | Shared | line 201: deleteTitle builds the confirmation title from the selected count |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | line 25: removeCustomWords writes the removal through the controller |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | line 42: DictionaryBrowserBar shows the selection bar with Add tag, Delete and Clear selection |
| `native/muesli-native/sources/muesli-native-app/dictionary-view.swift` | Handler | line 381: columnHeader selects or clears all shown words |
| `native/muesli-native/sources/muesli-native-app/dictionary-view.swift` | Handler | line 20: DictionaryView holds the selection and the delete confirmation |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-browser-tests.swift` | Automated test | Checks selection limits, tag edits, deletions and the count labels |

---

## 4. SOURCE METADATA

- Group: Dictionary
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictionary/dictionary-bulk-actions.md`
- Origin: fork-added (dictionary-sort-filter-tags)

Related references:
- [dictionary-tags.md](dictionary-tags.md) - Dictionary tags
- [dictionary-search-sort.md](dictionary-search-sort.md) - Dictionary search, sort and filters
