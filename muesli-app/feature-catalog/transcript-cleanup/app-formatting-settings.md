---
title: "Formatting by app settings"
description: "The App Formatting settings section lets a user add an app, pick a template and set capitalization and the final period for that app."
trigger_phrases:
  - "formatting by app settings"
  - "app formatting settings"
  - "set a writing style for each app"
  - "dictation formatting template"
version: 1.0.0.0
---

# Formatting by app settings

## 1. OVERVIEW

The App Formatting settings section lets a user add an app, pick a template and set capitalization and the final period for that app.

A user reaches it under "App Formatting" in the "Dictations" settings pane, or through "Set Up" on the one-time notice in the action bar of the Timeline and Dictations screens.

---

## 2. HOW IT WORKS

The section opens with the line "Set a writing style for each app." and lists one expandable row per app whose rule changes the text or whose row is expanded. The row shows the app icon, its name and the name of the template it follows, or "Custom". Expanding a row shows the "Template" menu, a "Preview" of `DictationFormattingTemplate.previewText` in the chosen style and a "Customize style" group with "Capitalization" and "Final period". The note under that group reads "Lowercase includes names, acronyms and links." and "Removing the final period keeps other punctuation."

"Add App…" opens a panel that accepts an application bundle. `addDictationFormattingApp` stores the bundle id and display name. The "Most-used apps" list ranks the apps that appear in recent dictation usage and marks a messaging app with a hint to try lowercase chat. A row offers "Customize" and a dismiss button that hides the suggestion for that app. "Remove App" deletes the rule.

"Save as Template…" opens a sheet with a "Template name" field and a "Save Template" button. `saveDictationFormattingTemplate` rejects an empty name, a name that repeats a built-in or saved template and a rule that changed in the meantime. The "My templates" group lists saved templates with a "Remove" button and states that removing a template keeps the formatting already applied to apps.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/dictation-formatting-settings-view.swift` | Handler | line 9: DictationFormattingSettingsView draws the app rows, the suggestions and the template sheet |
| `native/muesli-native/sources/muesli-native-app/muesli-controller+dictation-formatting.swift` | Handler | line 34: saveDictationFormattingTemplate stores a named template and links it to the app rule |
| `native/muesli-native/sources/muesli-native-app/dictation-app-formatting.swift` | Shared | line 72: DictationFormattingTemplate holds the built-in templates and the preview text the sheet renders |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the per-app `dictation_format_case_` and `dictation_format_period_` settings that the rows render |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Mounts the view as the "App Formatting" section of the "Dictations" pane |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/dictation-app-formatting-tests.swift` | Automated test | Drives `dictation_format_preset_` and `dictation_format_case_` and the template save rules this screen uses |

---

## 4. SOURCE METADATA

- Group: Transcript cleanup
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcript-cleanup/app-formatting-settings.md`
- Origin: upstream

Related references:
- [app-formatting.md](app-formatting.md) - Applies the rule to the dictated text
- [cleanup-prompts.md](cleanup-prompts.md) - Manages the neighbouring preset list of the cleanup section
