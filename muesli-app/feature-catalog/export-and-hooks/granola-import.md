---
title: "Import from Granola"
description: "Granola import reads a Granola CSV or ZIP export and adds each document as a meeting with its summary, notes and transcript."
trigger_phrases:
  - "import from granola"
  - "granola csv import"
  - "granola zip export"
  - "import granola meetings"
version: 1.0.0.0
---

# Import from Granola

## 1. OVERVIEW

Granola import reads a Granola CSV or ZIP export and adds each document as a meeting with its summary, notes and transcript.

The user meets it on the "Meetings" list through "Import from Granola…" in the action panel (Command-K). A sheet titled "Import from Granola" then shows an export guide, a file picker and a preview.

---

## 2. HOW IT WORKS

The user picks "Choose ZIP or CSV…" and selects files. `GranolaImport.read` accepts CSV and ZIP files, limits the input to `maximumBytes`, limits the uncompressed CSV to the same total and stops after `maximumMeetings`. For a ZIP it reads the archive directory first and rejects a damaged, encrypted or unsupported archive.

The sheet previews the parsed records, and its import button states the number of parsed records, which can include documents the import then skips. `importGranolaMeetings` then calls `importGranola` on a `DictationStore`, refreshes the app state and schedules an iCloud sync when at least one meeting arrived.

A CSV must carry the expected Granola header. The parser requires `document_id`, `user_email`, `document_title`, `workspace_name`, `document_created`, `summary`, `notes` and `transcript`, and a row with no summary, notes or transcript fails the file. Imported meetings land in a folder named "Granola". A document whose `syncIdentity` is already stored is skipped, and the report counts the imported and skipped records.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/granola-import-view.swift` | Handler | line 8: GranolaImportView shows the guide, the file picker and the preview |
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 928: screenActions opens the sheet from "Import from Granola…" in the action panel |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 1657: importGranolaMeetings stores the records and schedules a sync |
| `native/muesli-native/sources/muesli-core/granola-import.swift` | Shared | line 38: GranolaImport parses CSV and ZIP exports and bounds their size |
| `native/muesli-native/sources/muesli-core/dictation-store.swift` | Shared | line 7107: importGranola writes the meetings, reuses the "Granola" folder and skips known documents |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/granola-import-tests.swift` | Automated test | Covers CSV parsing, ZIP entry checks, duplicate skipping and the import report |

---

## 4. SOURCE METADATA

- Group: Export and hooks
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `export-and-hooks/granola-import.md`
- Origin: upstream

Related references:
- [meeting-export.md](meeting-export.md) - Writes an imported meeting to a file
- [icloud-sync.md](icloud-sync.md) - Sends imported meetings through the private iCloud database
