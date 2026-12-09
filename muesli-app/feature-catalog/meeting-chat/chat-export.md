---
title: "Export a chat answer"
description: "A finished chat answer can be copied or saved as Markdown or PDF with its numbered sources."
trigger_phrases:
  - "export a chat answer"
  - "copy chat answer"
  - "export chat answer as pdf"
  - "copy edited draft"
version: 1.0.0.0
---

# Export a chat answer

## 1. OVERVIEW

A finished chat answer can be copied or saved as Markdown or PDF with its numbered sources.

A user meets the Copy button and the Export menu under a completed answer in the Chat screen. Copy takes the answer text alone, and Export adds the question, the model and the source list.

---

## 2. HOW IT WORKS

The "Copy" button copies the answer text. Citation markers become bracketed numbers, Markdown links and HTML tags are removed, and bold markers are dropped. The clipboard holds no source list. The button label changes to "Copied" for a moment after a successful copy.

The "Export" menu offers "Export answer…". When the answer has an edited draft, the menu also offers "Copy edited draft" and "Export edited draft…". Both draft actions use the edited text. The export keeps the source list of the original answer and marks that the references belong to the original.

Export opens a save panel with a "Format:" popup for "PDF" or "Markdown". The Markdown export starts with the chat title, the question and the provider with the model, and it adds the context label when one exists. A "## Sources" section repeats each numbered source with its title, date and kind, adds the timestamp when the source has one, and indents the excerpt so meeting text stays plain. The excerpt it writes comes from `SpeakerNameCitationText`, so it shows the meeting's current speaker names while the passage still sits in the transcript. The stored citation keeps its original text. When coverage exists, a closing line names how many eligible saved meetings supplied evidence. The app opens the saved file after a successful write and shows the alert "Export failed" when the write fails.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-chat-exporter.swift` | Handler | line 7: MeetingChatExporter builds the clipboard text, the Markdown and the saved file |
| `native/muesli-native/sources/muesli-native-app/speaker-name-citation-text.swift` | Shared | line 26: shownExcerpts of `SpeakerNameCitationText` names the excerpts the export writes under "## Sources" |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-view.swift` | Handler | Draws the Copy button and the Export menu under a completed answer |
| `native/muesli-native/sources/muesli-native-app/meeting-exporter.swift` | Shared | Provides `ExportFormatAccessory` and `writePDF` for the save panel |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-chat-exporter-tests.swift` | Automated test | Checks the clipboard text, the Markdown source list and the PDF paging |

---

## 4. SOURCE METADATA

- Group: Meeting chat
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-chat/chat-export.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [chat-citations.md](chat-citations.md) - Chat citations
- [meeting-chat.md](meeting-chat.md) - Chat about meetings
- [speaker-names-in-outputs.md](../meetings-library/speaker-names-in-outputs.md) - Where speaker names reach the exported excerpts
