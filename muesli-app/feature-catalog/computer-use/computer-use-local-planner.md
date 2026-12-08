---
title: "On-device planner"
description: "The on-device planner chooses each computer use step with a local Gemma model instead of a hosted model."
trigger_phrases:
  - "on-device planner"
  - "local computer use planner"
  - "computer use planner backend"
  - "computer use planner model"
version: 1.0.0.0
---

# On-device planner

## 1. OVERVIEW

The on-device planner chooses each computer use step with a local Gemma model instead of a hosted model.

The user meets it in Settings, where "Computer use planner backend" switches the planner between "ChatGPT" and "On-device". During a computer use run the planner picks one action for the next step.

---

## 2. HOW IT WORKS

### Core behavior

`ComputerUsePlannerClient` builds the step request in `planNextTool` and sends it through `callTool`. When `isLocal` matches the configured planner model, the step goes to `ComputerUseLocalPlanner` instead of the hosted request.

The local call offers only the tools in `desktopTools`, filtered by `supportedTools`, as callable tools. The request text it receives still carries the documentation of the full tool catalog. The coordinate click tools and the browser tools fall outside that set, so the local model is not offered them. `move_cursor` is in the set. The call passes no screenshot to the local model and adds its own planner instructions to the system prompt.

The answer must be one native tool call for a supplied tool, with arguments that match that tool's schema. `decode` and `decodeNativeResponse` enforce the shape and raise `ComputerUsePlannerError` otherwise, except that `decodeNativeResponse` passes on the JSON parser's own error for an answer that is not JSON. A malformed answer gets one repair attempt that repeats the validation error and the allowed tool names. A rejected call is never executed. Cancellation is checked before and after generation, so a late answer cannot act.

### Settings

- "Computer use planner backend" (`cua_backend`) stores the first available local model in `computerUsePlannerModel`. With no local model it shows "Download Gemma in Models to use an on-device planner." and refuses the choice.
- "Computer use planner model" (`cua_model`) lists the hosted presets and the local planners. It shows "Download this on-device planner in Models first." when the stored local model is unavailable.
- `localPlannerIDs` on `SettingsModelAvailability` holds the available local planner identifiers.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/computer-use-local-planner.swift` | Shared | line 9: ComputerUseLocalPlanner holds the model list, the tool filter and the local call path |
| `native/muesli-native/sources/muesli-native-app/computer-use-planner-client.swift` | Shared | `planNextTool` and `callTool` route a step to the local planner when the model is local |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares `cua_backend` and `cua_model` and writes `computerUsePlannerModel` |
| `native/muesli-native/sources/muesli-native-app/settings-model-availability.swift` | Shared | Publishes `localPlannerIDs` from the available local planners |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-local-planner-tests.swift` | Automated test | Exercises `decode`, `decodeNativeResponse`, `callTool` and `supportedTools` |
| `native/muesli-native/tests/muesli-tests/computer-use-local-planner-benchmark-tests.swift` | Automated test | Runs `callTool` against an available local model when the benchmark flag is set |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/computer-use-local-planner.md`
- Origin: upstream

Related references:
- [computer-use-agent.md](computer-use-agent.md) - The computer use run that the planner drives
- [computer-use-settings.md](computer-use-settings.md) - Computer use settings
