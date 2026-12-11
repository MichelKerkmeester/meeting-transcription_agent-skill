---
title: "Summary thinking level"
description: "The summary thinking setting sets the reasoning effort that the ChatGPT and OpenAI summary models receive with a notes request."
trigger_phrases:
  - "summary thinking level"
  - "meeting summary thinking"
  - "summary_thinking"
  - "thinking level for meeting notes"
version: 1.0.0.0
---

# Summary thinking level

## 1. OVERVIEW

The summary thinking setting sets the reasoning effort that the ChatGPT and OpenAI summary models receive with a notes request.

A user meets it as the "Thinking" row of the "Meeting Summaries" section in the "Meetings" pane of Settings, and as a slider in the model menu of a meeting chat. Only the ChatGPT and OpenAI summary requests carry the effort.

---

## 2. HOW IT WORKS

The user moves the thinking slider. The app stores the choice in `meetingSummaryReasoningEffort`. `ReasoningEffortPolicy.selectableEfforts` returns the levels that the chosen model accepts. `ReasoningEffortPolicy.resolvedEffort` keeps the stored level when the model offers it and falls back to the model default otherwise. A model that the policy does not describe sends no effort.

`MeetingSummaryClient` reads the level for a summary request. The ChatGPT path hands it to `ChatGPTResponsesClient`, which writes a `reasoning` object with an `effort` value into the request. The OpenAI path writes `reasoning` into the request body when `ReasoningEffortPolicy.apiValue` returns a value.

The "Thinking" row appears only when the backend is ChatGPT or OpenAI and the model offers at least one level. The control is a discrete slider. A stored level that the current model does not offer is read as the level that `ReasoningEffortPolicy.resolvedEffort` returns. A choice the model does not offer carries the reason "This thinking level is unavailable for the selected model.".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | line 2382: meetingSummaryReasoningEffort declares the stored level and the policy that validates it |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Declares the `summary_thinking` setting and writes the chosen level |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Renders the "Thinking" row for the ChatGPT and OpenAI backends |
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | Puts the resolved effort into the OpenAI request body |
| `native/muesli-native/sources/muesli-native-app/chatgpt-responses-client.swift` | Shared | Puts the resolved effort into the ChatGPT request body |
| `native/muesli-native/sources/muesli-native-app/meeting-chat-model-picker.swift` | Handler | Shows the same setting as a slider in the chat model menu |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/models-tests.swift` | Automated test | Checks the effort each model reports and the fallback to the model default |
| `native/muesli-native/tests/muesli-tests/meeting-chat-client-tests.swift` | Automated test | Checks that a chat request and its retry keep the selected effort |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/summary-reasoning.md`
- Origin: upstream

Related references:
- [meeting-summary.md](meeting-summary.md) - Meeting notes by a model
- [summary-backend.md](summary-backend.md) - Meeting summary backend
