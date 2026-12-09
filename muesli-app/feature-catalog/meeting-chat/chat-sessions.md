---
title: "Chat sessions"
description: "Meeting chat keeps each conversation as a session that can be reopened, renamed or deleted."
trigger_phrases:
  - "chat sessions"
  - "reopen a chat"
  - "rename a chat"
  - "delete a chat"
version: 1.0.0.0
---

# Chat sessions

## 1. OVERVIEW

Meeting chat keeps each conversation as a session that can be reopened, renamed or deleted.

A user meets sessions in the "Chat" screen and in the "Conversations" list. Each saved chat keeps its title, its meeting scope and its turns.

---

## 2. HOW IT WORKS

The first send from an untitled composer creates a session through `createSession` with the title "New chat". The store records the meetings of a meeting selection and links an anchor meeting when the scope names a single meeting. The first turn then sets the automatic title from the first 64 characters of the question.

The "Chat" screen shows saved sessions with their titles and dates, and the "Recent chats" list repeats them on the empty screen. Selecting one calls `selectChat`, which shows the conversation while the turns load on the worker. The row menu in the "Conversations" list offers "Rename" and "Delete". Rename stores a manual title, and Delete removes the session and clears its drafts. The "New chat" button clears the selection and starts an untitled composer.

`sessions` returns the stored sessions ordered by the last update. The `sessions` method with a meeting identifier also returns a chat anchored to or scoped to a meeting or one whose answers used that meeting as evidence. `updateSession` moves the context start forward when the scope changes.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/meeting-chat-store.swift` | Shared | line 11: MeetingChatStore creates, lists, updates and deletes chat sessions |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-coordinator.swift` | Handler | line 585: selectChat switches to a session and reloads its turns |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-view.swift` | Handler | Draws the "Conversations" list and its "Rename" and "Delete" actions |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-chat-store-tests.swift` | Automated test | Checks that a session, its turn and an edited draft round trip through the store |

---

## 4. SOURCE METADATA

- Group: Meeting chat
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-chat/chat-sessions.md`
- Origin: upstream

Related references:
- [chat-scope.md](chat-scope.md) - Chat scope
- [meeting-chat.md](meeting-chat.md) - Chat about meetings
