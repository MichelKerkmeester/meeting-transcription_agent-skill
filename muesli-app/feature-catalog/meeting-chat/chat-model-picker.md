---
title: "Chat model choice"
description: "The model menu chooses the provider, the model and the thinking level that answer meeting chats and summaries."
trigger_phrases:
  - "chat model choice"
  - "meeting chat model"
  - "choose the chat provider"
  - "meeting summary thinking level"
version: 1.0.0.0
---

# Chat model choice

## 1. OVERVIEW

The model menu chooses the provider, the model and the thinking level that answer meeting chats and summaries.

A user opens it from the model name in the composer footer of the Chat screen.

---

## 2. HOW IT WORKS

The model name in the composer footer opens `MeetingChatModelPicker` in a popover. The footer button shows the current model, and for ChatGPT or OpenAI it adds the thinking level from `ReasoningEffortPolicy`.

The picker header is "Model". Its provider menu carries the accessibility label "Meeting AI provider" and reads `summary_source`. The menu keeps the current provider and the providers that `canUseSummaryProvider` accepts, disables a provider that `summary_source` marks as unavailable, and offers "Connect a provider…" to reach Settings. The list below selects the model of the active provider from `summary_gemma_model`, `summary_chatgpt_model`, `summary_openai_model`, `summary_anthropic_model`, `summary_claude_code_model` or `summary_openrouter_model`. A slider below the list sets `summary_thinking` when the chosen model offers thinking levels.

A change calls `MuesliController.setSettingFromUI`, which runs `applySetting` and reports a refused value with "Setting could not be changed". The picker marks its settings as "Shared with meeting summaries", and "AI Settings…" opens the Meetings pane of Settings.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-chat-model-picker.swift` | Handler | line 8: MeetingChatModelPicker holds the provider, model and thinking controls |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-view.swift` | Handler | Shows the model name in the footer and opens the popover |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `setSettingFromUI` passes a change to `applySetting` and reports a failure |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines `summary_source`, the model settings and `summary_thinking` |

### Validation And Tests

No test file names the symbols of this feature.

---

## 4. SOURCE METADATA

- Group: Meeting chat
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meeting-chat/chat-model-picker.md`
- Origin: upstream

Related references:
- [meeting-chat.md](meeting-chat.md) - Asks and answers questions about saved meetings
- [chat-sessions.md](chat-sessions.md) - Keeps each conversation and its answers
