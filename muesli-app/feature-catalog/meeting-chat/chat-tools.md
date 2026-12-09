---
title: "Chat library and document tools"
description: "The chat searches saved history and reads attached documents through registered tools."
trigger_phrases:
  - "chat library and document tools"
  - "search history tool"
  - "read attached document in chat"
  - "query history sql"
version: 1.0.0.0
---

# Chat library and document tools

## 1. OVERVIEW

The chat searches saved history and reads attached documents through registered tools.

The assistant uses these tools while answering a question in the Chat screen. The user does not open a separate screen for them, and the model receives only the tools that apply to the current request.

---

## 2. HOW IT WORKS

### History tools

The assistant can call `search_history` to find records in one class, `read_history` to open a returned handle and `query_history_sql` to run an analysis over the permitted tables. Before a SQL query runs, the meeting rows in the query copy are rewritten with the speaker names the meeting shows. Only that query copy changes and the stored text stays as it is. The history classes cover dictations, commands, chats, vidshots, Quill conversations, Cotypist sessions, screen history and recaps. Search returns a page of previews with handles, and a later page arrives through `next_cursor`. A read returns one bounded slice of text and a `next_offset` value until the record ends.

The library tools run only in a general chat. `execute` checks `permitsLibrary` before each call, and that check requires an explicitly empty meeting selection plus a session that allows requested meeting discovery. A failed history read returns the message "This history source could not be verified. This is not an empty result. Other classes may still be queried." A failed SQL query returns a `query_error` field.

### Document tools

Attached files use a separate tool set. `read_document` returns metadata when page is null and otherwise returns text or OCR for a page range. `search_document` finds a literal phrase from a start page, and `render_document_page` returns a page image when the summary backend is ChatGPT, OpenAI, OpenRouter or Anthropic. Each call takes a `document_id` issued in the attachment manifest. The tools never accept a path or a URL from the model.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/chat-library-tools.swift` | Shared | line 146: ChatLibraryTools executes history search, read and SQL calls for one turn |
| `native/muesli-native/sources/muesli-native-app/chat-history-sql.swift` | Handler | line 274: nameMeetingSpeakers writes the meeting's applied speaker names into the rows model SQL reads |
| `native/muesli-native/sources/muesli-native-app/chat-document-tools.swift` | Shared | line 82: ChatDocumentTools reads and searches the documents attached to the turn |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-native-harness.swift` | Shared | Registers the document tools and adds the library guidance to the prompt |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-coordinator.swift` | Handler | Creates the library and document tools when a request starts |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-task-runner-tests.swift` | Automated test | Checks that ChatLibraryTools reads history classes and keeps issued handles bound to the session |

---

## 4. SOURCE METADATA

- Group: Meeting chat
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-chat/chat-tools.md`
- Origin: fork-changed (speaker-identification)

Related references:
- [chat-attachments.md](chat-attachments.md) - Chat attachments
- [chat-retrieval.md](chat-retrieval.md) - Chat passage retrieval
- [speaker-names-in-outputs.md](../meetings-library/speaker-names-in-outputs.md) - Where speaker names reach the meeting text a query returns
