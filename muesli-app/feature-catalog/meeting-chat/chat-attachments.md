---
title: "Chat attachments"
description: "The composer attaches images, PDFs, Markdown and text files to a question and keeps each original file in place."
trigger_phrases:
  - "chat attachments"
  - "attach a file to a chat"
  - "attach a pdf to a question"
  - "chat file limits"
version: 1.0.0.0
---

# Chat attachments

## 1. OVERVIEW

The composer attaches images, PDFs, Markdown and text files to a question and keeps each original file in place.

A user picks the files with the paperclip button in the composer. The app stores a reference to each file on disk, not a copy.

---

## 2. HOW IT WORKS

The paperclip button opens a file importer limited to `ChatFileReader.supportedContentTypes`, which covers images, PDF, plain text and Markdown. `ChatFileReader.references` records a bookmark, a content digest, the kind and the byte count for each file, and a second selection of the same bytes fills one slot only. The composer shows a chip per file with its name, kind and size, plus a thumbnail for an image or a PDF, and it shows "Checking attachments…" while the list is prepared.

The limits sit in `ChatFileReader`: `maximumFiles` files with the image count bounded in `validateLimits`, `maximumFileBytes` for one file, `maximumTotalBytes` in total and `maximumContextCharacters` of text. Before a send, `withOriginal` reads the file again and compares the digest, so a changed file reports `ChatFileError.changed` and a file that is gone or cannot be read reports `ChatFileError.unavailable`.

An image needs a vision-capable provider, and the reader reports `ChatFileError.unsupportedProvider` for the other providers. `MeetingChatCoordinator.attachFiles` records the list for the composer and `removeFile` takes one file out. The note below the composer states that the originals stay in place and that a hosted provider receives the images and the document pages it requests.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/chat-file-reader.swift` | Shared | line 57: ChatFileReader resolves, checks and bounds each attachment |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-view.swift` | Handler | Runs the file importer and lays out the chips |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-attachment-preview.swift` | Handler | `MeetingChatAttachmentPreview` draws a chip and its thumbnail |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-coordinator.swift` | Shared | `attachFiles` and `removeFile` keep the list per conversation |
| `native/muesli-native/sources/muesli-core/chat-file-reference.swift` | Shared | `ChatFileReference` stores the reference with its kind and byte count |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/chat-attachment-tests.swift` | Automated test | Exercises `ChatFileReader` sizing, digests, changed files and provider limits |
| `native/muesli-native/tests/muesli-tests/chat-pdf-processing-tests.swift` | Automated test | Builds `ChatFileReader` references for the PDF document tools |

---

## 4. SOURCE METADATA

- Group: Meeting chat
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-chat/chat-attachments.md`
- Origin: upstream

Related references:
- [meeting-chat.md](meeting-chat.md) - Asks and answers questions about saved meetings
- [chat-tools.md](chat-tools.md) - Reads the documents a question needs
