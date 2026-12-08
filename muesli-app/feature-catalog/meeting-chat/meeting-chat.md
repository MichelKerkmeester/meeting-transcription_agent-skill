---
title: "Chat about meetings"
description: "The Chat screen answers questions about saved meetings with a model that reads the conversations in the chosen scope."
trigger_phrases:
  - "chat about meetings"
  - "ask a question about saved meetings"
  - "meeting chat composer"
  - "chat screen"
version: 1.0.0.0
---

# Chat about meetings

## 1. OVERVIEW

The Chat screen answers questions about saved meetings with a model that reads the conversations in the chosen scope.

A user opens it with "Chat" in the sidebar. The same composer also sits docked at the bottom of the "Timeline", "Dictations" and "Meetings" screens.

---

## 2. HOW IT WORKS

The user types a question in the composer and presses the button labelled "Send question". The coordinator refuses a question that runs past its length limit with "Keep your question within 2,000 characters."

`MeetingChatCoordinator.send` saves the turn and starts the answer. While the answer runs, `MeetingChatWaitingLabel` shows the phase text, such as "Finding meeting context". For the phases "Contacting meeting AI", "Writing answer" and "Preparing answer" it shows a changing phrase from `MeetingChatWaitingStatus` instead. The send button turns into a "Stop answer" button for the length of the request.

A finished answer appears in a `MeetingChatAnswerView` under its question. `MeetingChatView` marks a change of scope between turns with the turn label or with "Meeting context changed". When no meeting AI provider is connected, the view shows "Connect your meeting AI provider in AI Settings. Your question is saved here."

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-chat-view.swift` | Handler | line 11: MeetingChatView draws the header, the turns and the composer |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-coordinator.swift` | Shared | `send` reserves the turn and drives the answer |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-response-view.swift` | Shared | `MeetingChatAnswerView` renders the answer text |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Handler | Places the screen on the Chat tab and the docked composer on other tabs |
| `native/muesli-native/sources/muesli-core/meeting-chat-models.swift` | Shared | Holds the turn, the answer and the question length rule |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-chat-presentation-tests.swift` | Automated test | Calls `MeetingChatView.attributedAnswer` and `MeetingChatMentionQuery.find` |

---

## 4. SOURCE METADATA

- Group: Meeting chat
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-chat/meeting-chat.md`
- Origin: upstream

Related references:
- [chat-scope.md](chat-scope.md) - Sets which meetings a conversation can search
- [chat-citations.md](chat-citations.md) - Shows the sources behind each answer
