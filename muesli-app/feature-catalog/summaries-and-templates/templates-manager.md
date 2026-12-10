---
title: "Templates manager"
description: "The templates manager lists the custom meeting templates and lets the user create, edit, delete, export and import them."
trigger_phrases:
  - "templates manager"
  - "manage templates"
  - "custom meeting templates"
  - "new meeting template"
version: 1.0.0.0
---

# Templates manager

## 1. OVERVIEW

The templates manager lists the custom meeting templates and lets the user create, edit, delete, export and import them.

In this fork the manager exports the custom templates to a JSON file and imports them again, and a name match replaces the prompt or the icon of an existing template.

A user opens it with "Manage Templates…" in the "Meeting Notes" section of the "Meetings" pane of Settings, or from the template menu of a meeting.

---

## 2. HOW IT WORKS

### Editing

The window is titled "Manage Templates" and lists each custom template with its icon, its name and the first two lines of its prompt. "New template" opens an editor with a "Name" field, an "Icon" disclosure and a "Prompt" field. "Create template" and "Save changes" trim both texts and refuse an empty one with a message under the field. "Edit" loads a template into the same editor. "Delete" removes a template after a confirmation alert, and a deleted default template returns the default to `MeetingTemplates.autoID`.

### Import and export

"Import" opens a file panel titled "Import muesli Templates" and accepts one JSON file. "Export" opens a save panel that suggests the name `muesli-templates.json` and writes the chosen file. `CustomMeetingTemplateCodec` writes a plain array of name, prompt and icon with no ids, and it reads either that array or a config object that holds a `custom_meeting_templates` list. The import merges by a lowercased name. A new name gets a fresh id. A known name with a different prompt or icon is replaced. The result appears in an alert titled "Templates". It states the added, updated and skipped counts when the import added or updated a template, and a plain message otherwise. An import that starts while another one runs is refused.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-templates-manager-view.swift` | Handler | line 42: MeetingTemplatesManagerView draws the list, the editor and the file panels |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 4409: createCustomMeetingTemplate stores a new custom template |
| `native/muesli-native/sources/muesli-native-app/meeting-template-file-operations.swift` | Handler | Runs the import and export tasks and reports the result |
| `native/muesli-native/sources/muesli-core/custom-meeting-template-codec.swift` | Shared | Encodes the portable file and merges imported templates |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Offers the "Manage Templates…" action |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-template-file-operations-tests.swift` | Automated test | Checks the import message, the export file and a refused file |
| `native/muesli-native/tests/muesli-tests/custom-meeting-template-codec-tests.swift` | Automated test | Checks the portable array and the merge by name |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/templates-manager.md`
- Origin: fork-changed (template-transfer-and-snapshot-fallback)

Related references:
- [meeting-templates.md](meeting-templates.md) - Meeting note templates
- [template-export-import.md](template-export-import.md) - Export and import templates
