---
title: "Chat passage retrieval"
description: "Meeting chat picks short passages from the meetings in scope and sends them to the model as evidence."
trigger_phrases:
  - "chat passage retrieval"
  - "meeting chat retrieval"
  - "how chat picks meeting passages"
  - "question stop words"
version: 1.0.0.0
---

# Chat passage retrieval

## 1. OVERVIEW

Meeting chat picks short passages from the meetings in scope and sends them to the model as evidence.

A user meets this behavior when asking a question in the Chat screen. The chosen scope decides which meetings and which date range supply passages.

In this fork, `MeetingChatRetrieval` detects the language of each question segment and adds that language's stop words, including the Dutch list, to the English core set.

---

## 2. HOW IT WORKS

### Passage selection

When the user sends a question, `retrieve` limits the index to the chat scope. The scope can name all saved meetings, one folder, selected meetings and a date range. The method first rebuilds entries for meetings marked as changed. It then collects candidates from the full text index when that index is available and falls back to a text match over the passage column. It keeps a bounded candidate set, drops note passages that hold only a heading and assigns a source key to each selected passage. When the chat scope names specific meetings and the caller asks for scope context, the method also fills the packet with representative passages from those meetings, even when the question words do not occur there.

### Question words and language

`questionTokens` splits the question and the two most recent previous questions into words. Each segment gets its own language detection. A detected language other than English adds that language's stop words from `queryStopWords` on `InsightsWordAnalyzer`. A weak or absent hypothesis falls back to the English core set. The Dutch list contains `wat`, `het`, `een` and `de`, so a Dutch question does not search for its own question words and articles.

### Evidence and coverage

The evidence records each used meeting with its revision, and the store rejects an answer when a revision changes before completion. The packet also carries the speaker names each used meeting shows, read once for the request. The excerpts the model reads show those names in place of the stored speaker labels, and the stored passages keep their labels. The coverage counts the eligible meetings and the meetings that supplied a passage. In a broad recap, or in a chat scope with specific meetings when the caller asks for scope context, it marks a partial recap when the candidate set or the packet limit cuts the source set.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/meeting-chat-retrieval.swift` | Shared | line 11: MeetingChatRetrieval selects passages and builds the evidence packet |
| `native/muesli-native/sources/muesli-core/insights-word-analyzer.swift` | Shared | line 49: queryStopWords exposes the stop word set for each detected language |
| `native/muesli-native/sources/muesli-core/meeting-chat-passages.swift` | Shared | Splits transcript lines and note paragraphs into passages |
| `native/muesli-native/sources/muesli-native-app/speaker-name-chat-input.swift` | Shared | line 14: attachingNames of `SpeakerNameChatInput` reads each meeting's speaker names into the evidence packet |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-coordinator.swift` | Handler | Runs `retrieve` for the sent question and for tool searches |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-chat-retrieval-tests.swift` | Automated test | Checks the language-based stop word sets and the Dutch token filtering |

---

## 4. SOURCE METADATA

- Group: Meeting chat
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-chat/chat-retrieval.md`
- Origin: fork-changed (meeting-chat-excerpt-cap-and-stop-words)

Related references:
- [chat-citations.md](chat-citations.md) - Chat citations
- [chat-tools.md](chat-tools.md) - Chat library and document tools
- [speaker-names-in-outputs.md](../meetings-library/speaker-names-in-outputs.md) - Where speaker names reach the passages a chat model reads
