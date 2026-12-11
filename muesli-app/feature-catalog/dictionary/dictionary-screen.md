---
title: "Dictionary screen"
description: "The Dictionary destination lists saved words and lets a person add, edit, tag, filter and delete them."
trigger_phrases:
  - "dictionary screen"
  - "dictionary destination"
  - "custom words list"
  - "edit dictionary words"
version: 1.0.0.0
---

# Dictionary screen

## 1. OVERVIEW

The Dictionary destination lists saved words and lets a person add, edit, tag, filter and delete them.

A person opens it from the "Dictionary" item in the sidebar. Every edit goes through the controller, which writes the word list into the app config.

---

## 2. HOW IT WORKS

The header shows the title "Dictionary" with the buttons "Import", "Export" and "Add new". Below it the page has two sections. "Suggestions" holds the switch "Dictionary suggestions" with its one-line explanation. "Words" holds the word table with the column heads "Word", "Replace with", "Threshold" and "Tags". "Add new" opens a row with the fields "Word" and "Replace with" and a threshold control. The checkmark button "Add word" saves the entry through `addCustomWord`. Turning "Dictionary suggestions" on without Accessibility permission shows the alert "Enable Accessibility?" instead of a saved setting.

Each saved row is an editor with the same two fields, a threshold popover, a tags cell and the buttons "Save word" and "Delete word". "Save word" stays disabled while nothing has changed or the word is empty. The row toggles mark words for a bulk delete. A confirmation dialog asks before `removeCustomWords` runs. An empty list shows "No custom words yet" with the line "Add words that transcription frequently gets wrong" and its own "Add new" button.

`DictionaryBrowserBar` holds the search field, the sort picker and the replacement, threshold and tag filters. `DictionaryBrowser.visible` returns the matching rows in the chosen order. The bar reports how many words are shown against the total.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictionary-view.swift` | Handler | line 21: DictionaryView renders the header, the add row and the word editors |
| `native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | Handler | `DictionaryBrowserBar` holds the search field, the sort picker and the filters. The bulk edit calls on the controller live here |
| `native/muesli-native/sources/muesli-core/dictionary-browser.swift` | Shared | `DictionaryBrowser.visible` filters and sorts the rows |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `addCustomWord`, `updateCustomWord` and `removeCustomWord` write the config |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Routes the `dictionary` destination to `DictionaryView` |
| `native/muesli-native/sources/muesli-native-app/sidebar-order.swift` | Shared | Names the destination "Dictionary" and gives it a sidebar icon |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictionary-browser-tests.swift` | Automated test | Checks search, filters, sort order and the count labels the bar shows |

---

## 4. SOURCE METADATA

- Group: Dictionary
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictionary/dictionary-screen.md`
- Origin: fork-changed (dictionary-sort-filter-tags)

Related references:
- [dictionary-import-export.md](dictionary-import-export.md) - Import and export the dictionary
- [dictionary-search-sort.md](dictionary-search-sort.md) - Dictionary search, sort and filters
