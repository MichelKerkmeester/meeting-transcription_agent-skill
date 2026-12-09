---
title: "Custom LLM endpoint"
description: "The Custom LLM backend sends meeting notes to an OpenAI-compatible or Anthropic Messages endpoint that the user runs."
trigger_phrases:
  - "custom llm endpoint"
  - "custom llm"
  - "openai compatible endpoint"
  - "anthropic messages endpoint"
version: 1.0.0.0
---

# Custom LLM endpoint

## 1. OVERVIEW

The Custom LLM backend sends meeting notes to an OpenAI-compatible or Anthropic Messages endpoint that the user runs.

A user meets it in the "Meeting Summaries" section after choosing Custom LLM as the summary backend.

---

## 2. HOW IT WORKS

`customLLMSettingsRows` adds the "API Format", "Endpoint", "API Key", "API Key Command", "Headers" and "Model" rows. "API Format" chooses OpenAI-compatible or Anthropic Messages. The endpoint may be a base URL or a full request URL.

`resolveCustomLLMURL` adds `v1/chat/completions` for OpenAI-compatible and `v1/messages` for Anthropic Messages. An empty endpoint falls back to `http://localhost:8080/v1/chat/completions` or `https://api.anthropic.com/v1/messages`. The "HTTPS setup" note describes HTTPS and reverse proxy options for the endpoint.

"API Key Command" runs a command with the user's permissions before each request. Non-empty output replaces the saved key. "Headers" adds authentication or routing headers. They are kept with the credentials in the Keychain and are stripped from the config file. A model is required. Anthropic Messages also needs a key. An OpenAI-compatible server may run without one.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 1837: customLLMSettingsRows adds the endpoint rows to the "Meeting Summaries" section |
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | Resolves the endpoint URL and sends notes through it |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Declares `customLLMURL`, `customLLMModel` and `CustomLLMFormat` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-summary-client-tests.swift` | Automated test | Checks how base URLs gain a chat completions or messages path |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/custom-llm-endpoint.md`
- Origin: upstream

Related references:
- [local-llm-servers.md](local-llm-servers.md) - Uses an Ollama or LM Studio server instead
- [summary-backend.md](summary-backend.md) - Chooses the backend that reads the endpoint
