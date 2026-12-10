---
title: "Cleanup prompts manager"
description: "Users write the cleanup instructions as named presets and choose which preset the cleanup model receives."
trigger_phrases:
  - "cleanup prompts manager"
  - "cleanup presets"
  - "manage cleanup presets"
  - "custom cleanup prompt"
version: 1.0.0.0
---

# Cleanup prompts manager

## 1. OVERVIEW

Users write the cleanup instructions as named presets and choose which preset the cleanup model receives.

The manager opens as a sheet from the "Manage Presets…" button under the "Cleanup preset" row in the "Dictation Cleanup" section of the "Dictations" settings pane.

---

## 2. HOW IT WORKS

### Presets and editor

The sheet is titled "Manage Cleanup Presets" and carries the line "Create reusable prompts for local and cloud dictation cleanup." It lists "Built-in Presets" and "Custom Presets". `TranscriptCleanupPrompts.builtIns` holds "Default Cleanup", which carries `PostProcessorOption.defaultSystemPrompt`. The active preset is marked "Active".

A built-in row offers "Use" and "Duplicate". A custom row offers "Use", "Edit" and "Delete". "New preset" opens an editor with a "Name" field and a "Prompt" field. Saving refuses an empty name, a name that repeats another preset and an empty prompt. "Duplicate" seeds the editor with the source prompt and a numbered copy of its name, counting up to 99 until the name is free.

### What saving changes

`createTranscriptCleanupPrompt` and `updateTranscriptCleanupPrompt` store the preset in `customTranscriptCleanupPrompts` through `updateConfig`. `selectTranscriptCleanupPrompt` also writes the preset text to `postProcessorSystemPrompt`, which is the text the cleanup request carries. `deleteTranscriptCleanupPrompt` removes the preset and, if it was active, falls back to `TranscriptCleanupPrompts.defaultID` with the default prompt. The delete alert states that existing dictations are not affected.

When the selected cleanup model uses trained instructions, the section shows a "Cleanup prompt" row with "Built in" instead of this manager.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/transcript-cleanup-prompts-manager-view.swift` | Handler | line 8: TranscriptCleanupPromptsManagerView draws the preset list, the editor and the delete alert |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 4331: selectTranscriptCleanupPrompt stores the active preset and copies its text into the cleanup prompt |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 1802: TranscriptCleanupPrompts resolves a preset id to its name and prompt |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1588: cleanupPromptSettings shows the "Cleanup preset" row and opens the manager |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the `cleanup_preset` setting over `TranscriptCleanupPrompts.presets(custom:)` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks that a saved custom preset survives a config round trip and that a deleted preset resolves to the default |

---

## 4. SOURCE METADATA

- Group: Transcript cleanup
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcript-cleanup/cleanup-prompts.md`
- Origin: upstream

Related references:
- [transcript-cleanup.md](transcript-cleanup.md) - Sends the transcript through the selected preset
- [cleanup-source.md](cleanup-source.md) - Supplies the cleanup model releases this preset runs on
