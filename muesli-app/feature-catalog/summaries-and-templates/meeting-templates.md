---
title: "Meeting note templates"
description: "A meeting template gives the summary model the sections to follow for one meeting."
trigger_phrases:
  - "meeting note templates"
  - "meeting template"
  - "default meeting template"
  - "built-in templates"
version: 1.0.0.0
---

# Meeting note templates

## 1. OVERVIEW

A meeting template gives the summary model the sections to follow for one meeting.

A user picks a template in the template menu of a recording meeting, or sets a default in the "Meeting Notes" section of the "Meetings" pane of Settings.

---

## 2. HOW IT WORKS

### Template definitions

`MeetingTemplates` holds the `MeetingTemplates.auto` definition, the `builtIns` list and the custom definitions built from `CustomMeetingTemplate` entries. Each `MeetingTemplateDefinition` carries an id, a title, an icon, a kind and a prompt body. The prompt body names the sections of the notes and the guidance for each one. A `MeetingTemplateSnapshot` copies the id, the name, the kind and the prompt.

### Resolution

`resolveSnapshot` returns the requested template. When the request is empty or names the auto template, it uses the configured `defaultMeetingTemplateID` and falls back to auto. `resolveExactSnapshot` returns nil for an id that no longer resolves, and the app then reports that the template is gone. `MeetingTemplates.snapshot` reuses the id, the name and the prompt stored on the meeting record when all three exist, and otherwise resolves the template by id. In this fork a stored prompt is kept when only the name is missing.

### Where the prompt goes

`summaryInstructions` closes the system prompt with "Follow this note template exactly:" and the template prompt, so the model receives the sections of the template as its instructions. A recording meeting shows a menu whose label reads "Template:" followed by the template name, with a "Built-in Templates" section, a "Custom Templates" section when custom templates exist and a "Manage Templates…" action. The default setting with the `meeting_template` id offers the auto template, the built-in templates and the custom templates.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/meeting-templates.swift` | Shared | line 96: MeetingTemplates declares the auto template, the built-ins and the resolution rules |
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | Places the template prompt in the summary instructions |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Resolves the template of a meeting and applies a chosen template |
| `native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | Handler | Shows the template menu on a recording meeting |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Declares the `meeting_template` default setting |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-templates-default-fallback-tests.swift` | Automated test | Checks the resolution order and the stored snapshot fallback |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/meeting-templates.md`
- Origin: fork-changed (template-transfer-and-snapshot-fallback)

Related references:
- [templates-manager.md](templates-manager.md) - Templates manager
- [resummarize.md](resummarize.md) - Re-summarize a meeting
