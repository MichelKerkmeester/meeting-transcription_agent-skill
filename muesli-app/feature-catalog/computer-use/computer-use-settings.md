---
title: "Computer use settings"
description: "The Computer Use settings choose the planner, the planner backend and model, the thinking effort and the execution timeout."
trigger_phrases:
  - "computer use settings"
  - "planner model settings"
  - "computer use timeout"
  - "on-device planner setting"
version: 1.0.0.0
---

# Computer use settings

## 1. OVERVIEW

The Computer Use settings choose the planner, the planner backend and model, the thinking effort and the execution timeout.

A person meets them in the "Computer Use" section of the "Experimental" settings pane. A spoken command can change a Muesli setting through `ComputerUseSettings`.

---

## 2. HOW IT WORKS

The section shows "Enable planner" with the `cua_planner` setting, "Planner backend" with `cua_backend` and "Planner model" with `cua_model`. A ChatGPT planner model that lists selectable efforts also shows "Thinking" with `cua_thinking`. It also shows "Execution timeout" with `computerUseTimeoutSeconds`. The backend menu offers "ChatGPT" and "On-device".

The "Planner model" control limits its choices to `computerUsePlannerModels` for "ChatGPT" and to the available local planner models for "On-device". The backend choice stores a model ID on `computerUsePlannerModel`. "ChatGPT" clears the value, so the `plannerModel` method on `ComputerUsePlannerClient` returns `defaultModel`. "On-device" stores the first available model from `ComputerUseLocalPlanner`. The choice reports "Download Gemma in Models to use an on-device planner." when no local model is available.

The planner settings live in the Muesli settings catalog. A spoken command can change a catalog setting through `ComputerUseSettings`. Its `run` method gives the planner a public index, lets it inspect a setting, ask a question and apply a setting. A command about another app returns no settings result, so the desktop planner handles it. The default `planningTimeout` is 180 seconds. Time spent answering questions does not consume that budget.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/computer-use-settings.swift` | Handler | line 13: ComputerUseSettings interprets a spoken command as a settings request or hands it to the desktop planner. |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Builds the "Computer Use" section with the planner, backend, model, thinking and timeout controls. |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the `cua_planner`, `cua_backend`, `cua_model` and `cua_thinking` settings. |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Declares `computerUsePlannerModel` and `computerUseTimeoutSeconds`. |
| `native/muesli-native/sources/muesli-native-app/computer-use-planner-client.swift` | Shared | Selects the planner model and the default model. |
| `native/muesli-native/sources/muesli-native-app/computer-use-local-planner.swift` | Shared | Supplies the on-device planner models and the `isLocal` check. |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-settings-tests.swift` | Automated test | Checks setting changes, questions and prompt refusals in `ComputerUseSettings`. |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/computer-use-settings.md`
- Origin: upstream

Related references:
- [computer-use-agent.md](computer-use-agent.md) - The desktop run that starts when the command is not a settings request.
- [computer-use-local-planner.md](computer-use-local-planner.md) - The on-device planner behind the "On-device" choice.
