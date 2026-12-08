---
title: "Claude Code summaries"
description: "Claude Code summaries run the installed Claude Code command line on this Mac to write meeting notes from the transcript."
trigger_phrases:
  - "claude code summaries"
  - "claude code"
  - "claude code meeting notes"
  - "claude cli summary"
version: 1.0.0.0
---

# Claude Code summaries

## 1. OVERVIEW

Claude Code summaries run the installed Claude Code command line on this Mac to write meeting notes from the transcript.

A user selects "Claude Code" as the "Summary backend" in Settings and signs in with the Claude Code account on this Mac.

---

## 2. HOW IT WORKS

A user selects "Claude Code" as the "Summary backend". The "Account" row shows "Connected to Claude Code" when `ClaudeCodeSummarizer.authenticationStatus` reports `.signedIn`. When the CLI is signed out, the row offers a sign-in button and "Check again". The sign-in button opens Terminal and runs the Claude Code executable with `auth login`.

`ClaudeCodeSummarizer.run` finds the `claude` executable from the configured path or from `PATH` and common install folders. It sends the template instructions as the prompt and the transcript on standard input. The arguments ask for JSON output. They disable slash commands and MCP configuration and allow no tools. The app reads only a final `result` message.

The "Model" row follows the Claude Code model preference by default. "Advanced" holds "Custom executable path" and "Custom model ID". When the CLI is missing, the backend is not configured. When the CLI fails during a run, the completion receives a `ClaudeCodeSummaryError` with a `CLAUDE_CODE_` diagnostic code and the saved notes stay.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-core/claude-code-summarizer.swift` | Shared | line 78: ClaudeCodeSummarizer locates and runs the CLI and parses its result |
| `native/muesli-native/sources/muesli-native-app/meeting-summary-client.swift` | Shared | Routes the `claude_code` backend to `ClaudeCodeSummarizer.run` |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Account" status, the sign-in action and the executable path picker |
| `native/muesli-native/sources/muesli-native-app/claude-code-sign-in-launcher.swift` | Shared | Opens Terminal with the CLI `auth login` command for the sign-in |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Declares the `claudeCode` option with the label "Claude Code" |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/claude-code-summarizer-tests.swift` | Automated test | Checks the CLI run, sign-in status, error parsing and instruction limits |
| `native/muesli-native/tests/muesli-tests/meetings-navigation-tests.swift` | Automated test | Checks that a Claude Code failure leaves the saved notes unchanged |

---

## 4. SOURCE METADATA

- Group: Summaries and templates
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `summaries-and-templates/claude-code-backend.md`
- Origin: upstream

Related references:
- [summary-backend.md](summary-backend.md) - Meeting summary backend
- [anthropic-api.md](anthropic-api.md) - Anthropic API summaries
