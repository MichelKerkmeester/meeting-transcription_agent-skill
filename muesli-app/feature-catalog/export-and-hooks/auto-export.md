---
title: "Automatic Markdown export"
description: "Automatic export writes a finished meeting to a folder the user chooses, as Markdown, PDF or both."
trigger_phrases:
  - "automatic markdown export"
  - "auto-export meetings"
  - "meeting export folder"
  - "automatic meeting export"
version: 1.0.0.0
---

# Automatic Markdown export

## 1. OVERVIEW

Automatic export writes a finished meeting to a folder the user chooses, as Markdown, PDF or both.

The user meets it in Settings, in the "Auto Export" section, with the "Auto-export meetings" switch, the "Destination folder" picker, the "Content" menu and the "File format" menu. In this fork, a repeated export of the same meeting replaces its earlier export file and the export log rotates into a second file.

---

## 2. HOW IT WORKS

### Core behavior

`MeetingMarkdownAutoExporter` returns from `exportIfConfigured` at once unless `autoExportMarkdownEnabled` is on. `performExport` trims `autoExportMarkdownFolderPath`, refuses an empty path and a path that is not absolute, creates the folder and builds the Markdown with `MeetingExporter.buildMarkdown`.

`persistCompletedMeetingResultAndDispatchHook` reads the meeting's applied speaker names and hands them to the exporter. `performExport` passes them to `MeetingExporter.buildMarkdown`, so a "Transcript" or "Full Meeting" file shows an applied name on the label at the start of a line. A name that is empty or is only an address or a phone number is left out.

The exporter writes the formats that `resolvedAutoExportFileFormat` includes. The file name adds a date from the meeting `startTime` when the app can parse it, and continues with the title stem from `suggestedFilename`.

### Repeated exports

The exporter keeps `meeting-markdown-export-index.json` beside its log. An entry records the path, the content kind, the size and the modification date. When the indexed file still matches all of them, the next export of the same meeting replaces that file. When the file changed, moved or holds another content kind, the export takes the next free name.

### Log

Each export attempt appends a line to `meeting-markdown-export.log`. `rotateLogIfNeeded` moves the log to `meeting-markdown-export.log.1` once its size passes `maxLogBytes`.

### Settings

"Content" comes from `MeetingExportContent` with the labels "Notes", "Transcript" and "Full Meeting". "File format" comes from `MeetingAutoExportFileFormat` with the labels "Markdown", "PDF" and "Markdown and PDF".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-markdown-auto-exporter.swift` | Shared | line 68: MeetingMarkdownAutoExporter writes each export from the speaker names it is given, keeps the index and rotates the log |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 10273: persistCompletedMeetingResultAndDispatchHook starts the export after the meeting is stored and passes its applied speaker names |
| `native/muesli-native/sources/muesli-native-app/meeting-exporter.swift` | Handler | line 111: buildMarkdown composes the text the exporter writes and resolves the transcript through the applied speaker names |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 3714: autoExportFolderPicker chooses and clears the destination folder |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares the auto-export switch and the content and format menus |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-markdown-auto-exporter-tests.swift` | Automated test | Covers the destination rules, the replacement of an earlier file and the log rotation |

---

## 4. SOURCE METADATA

- Group: Export and hooks
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `export-and-hooks/auto-export.md`
- Origin: fork-changed (auto-export-overwrite-and-log-rotation)

Related references:
- [meeting-export.md](meeting-export.md) - Writes one meeting from its Export menu
- [meeting-hook.md](meeting-hook.md) - Runs an executable after a meeting ends
- [speaker-names-in-outputs.md](../meetings-library/speaker-names-in-outputs.md) - The full story of the applied names in exports and command output
