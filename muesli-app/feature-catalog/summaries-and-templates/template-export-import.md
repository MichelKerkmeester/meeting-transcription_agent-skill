---
title: "Export and import templates"
description: "The templates manager exports custom meeting templates to a JSON file and imports them back into the template list."
trigger_phrases:
  - "export and import templates"
  - "import meeting templates"
  - "export meeting templates"
  - "muesli templates json"
version: 1.0.0.0
---

# Export and import templates

## 1. OVERVIEW

The templates manager exports custom meeting templates to a JSON file and imports them back into the template list.

In this fork, the templates manager writes custom meeting templates to a JSON file and reads them back. A user finds the "Import" and "Export" actions in the "Manage Templates" window.

---

## 2. HOW IT WORKS

A user opens the "Manage Templates" window from Settings or from a meeting and chooses "Export". The save panel suggests `muesli-templates.json` and allows JSON content. The app writes an array of objects with `name`, `prompt` and `icon` fields and reports the number of exported templates in a "Templates" alert.

Choosing "Import" opens a panel that accepts a single JSON file. The app decodes a portable template array or a muesli config file with a `custom_meeting_templates` array. It merges the templates into the current list by trimmed, lowercased name. An existing template keeps its ID and name when the prompt or icon changes. A new template gets a fresh ID. When templates change, the result message names the counts of new, updated and skipped templates and lists the names whose prompt or icon changed.

The app skips an entry with an empty name, an empty prompt or a name repeated inside the same file. When the file is not a template list, the app reports that it could not import the templates and leaves the list unchanged. A second import is refused while one is still running. If the merged list cannot be saved, the app reports that the templates stay active until Muesli quits.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-template-file-operations.swift` | Handler | line 64: exportTemplates writes the current template list to the chosen JSON file |
| `native/muesli-native/sources/muesli-core/custom-meeting-template-codec.swift` | Shared | Decodes the portable array or the config shape and merges templates by name |
| `native/muesli-native/sources/muesli-native-app/meeting-templates-manager-view.swift` | Handler | Provides the "Import" and "Export" buttons and the JSON file panels |
| `native/muesli-native/sources/muesli-core/meeting-templates.swift` | Shared | Defines `CustomMeetingTemplate` with its name, prompt and icon |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/custom-meeting-template-codec-tests.swift` | Automated test | Checks portable encoding, config shape decoding and merge counts |
| `native/muesli-native/tests/muesli-tests/meeting-template-file-operations-tests.swift` | Automated test | Checks export and import messages, invalid files and the single-import guard |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/template-export-import.md`
- Origin: fork-added (template-transfer-and-snapshot-fallback)

Related references:
- [templates-manager.md](templates-manager.md) - Manages custom meeting templates
- [meeting-templates.md](meeting-templates.md) - Meeting note templates
