---
title: "Meeting summary backend"
description: "The Summary backend menu chooses which service writes meeting notes and supplies the model for meeting chat."
trigger_phrases:
  - "meeting summary backend"
  - "summary backend"
  - "choose summary model"
  - "meetings backend"
version: 1.0.0.0
---

# Meeting summary backend

## 1. OVERVIEW

The Summary backend menu chooses which service writes meeting notes and supplies the model for meeting chat.

The row sits in the "Meeting Summaries" section of Settings. The menu bar offers the same list under "Meetings Backend".

---

## 2. HOW IT WORKS

The "Summary backend" row uses the `summary_source` control. Its menu comes from `selectable`, which leaves out Claude Code when muesli cannot find the executable and Claude Code is not the selected backend.

The choice is stored in `meetingSummaryBackend`. The backend lookup in `MeetingSummaryBackendOption` returns ChatGPT when the value is empty or unknown. `summaryConfiguration` copies the config with another backend and model for one request without changing the saved default.

When muesli writes notes, `summarizeOnce` sends the request to the function for the chosen service. `MeetingTextGenerationClient` reads the same setting for meeting chat. Its `makeRequest` builds the URL and model for the HTTP services and applies the credential. `generate` routes the request through ChatGPT, Claude Code or an HTTP call.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meeting-text-generation-client.swift` | Shared | line 56: MeetingTextGenerationClient builds and sends text requests for the selected backend |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Declares `MeetingSummaryBackendOption` and `meetingSummaryBackend` |
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | Routes note generation to a function for each service |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Summary backend" row in the "Meeting Summaries" section |
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | Shows the "Meetings Backend" submenu |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meeting-chat-context-budget-tests.swift` | Automated test | Checks that `makeRequest` applies the output budget for the selected backend |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/summary-backend.md`
- Origin: upstream

Related references:
- [meeting-summary.md](meeting-summary.md) - Writes the notes with the chosen service
- [custom-llm-endpoint.md](custom-llm-endpoint.md) - Sends the notes to a server the user runs
