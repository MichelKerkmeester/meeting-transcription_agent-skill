---
title: "Anthropic API summaries"
description: "Anthropic API summaries send the meeting transcript to the Anthropic Messages API and save the returned notes."
trigger_phrases:
  - "anthropic api summaries"
  - "anthropic"
  - "anthropic api key"
  - "claude api meeting notes"
version: 1.0.0.0
---

# Anthropic API summaries

## 1. OVERVIEW

Anthropic API summaries send the meeting transcript to the Anthropic Messages API and save the returned notes.

A user selects "Anthropic" as the "Summary backend" in Settings and enters an API key from the Claude Console.

---

## 2. HOW IT WORKS

A user selects "Anthropic" as the "Summary backend" and enters a key from the Claude Console in the "API Key" row. The "Model" row lists Anthropic models. "Custom model ID" accepts a model ID that is not in the list. "Workspace ID" adds an optional workspace.

`AnthropicAPISettings.resolvedValue` trims an environment value and the saved value. A nonblank `ANTHROPIC_API_KEY` overrides the saved `anthropicAPIKey` and a nonblank `ANTHROPIC_WORKSPACE_ID` overrides `anthropicWorkspaceID`. `MeetingSummaryClient.resolvedAnthropicAPIKey` and `resolvedAnthropicWorkspaceID` call it.

`MeetingSummaryClient` calls `summarizeWithAnthropicMessages` with the template instructions and the transcript. That function sends the request to `https://api.anthropic.com/v1/messages`. `AnthropicAPIRequest.make` sets the `anthropic-version` header, sends `x-api-key` and adds `anthropic-workspace-id` when a workspace is set. The `transcribe` command resolves the same key and workspace through `AnthropicAPISettings`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/anthropic-api-settings.swift` | Shared | line 6: AnthropicAPISettings resolves the API key and workspace from an environment value or the saved value |
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | Resolves the Anthropic credentials and routes the request to the Messages API |
| `native/muesli-native/sources/muesli-core/anthropic-api-request.swift` | Shared | Builds the POST request with the Anthropic headers |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "API Key", "Model", "Custom model ID" and "Workspace ID" rows |
| `native/muesli-native/sources/muesli-cli/transcribe-command.swift` | Handler | Resolves the same key and workspace in the `transcribe` command |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-summary-client-tests.swift` | Automated test | Checks the saved key fallback and the Anthropic request headers |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/anthropic-api.md`
- Origin: upstream

Related references:
- [summary-backend.md](summary-backend.md) - Meeting summary backend
- [openai-api.md](openai-api.md) - OpenAI API summaries
