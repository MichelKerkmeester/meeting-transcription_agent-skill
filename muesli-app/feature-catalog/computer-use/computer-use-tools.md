---
title: "Computer use actions"
description: "The computer use actions are the screen reads, clicks, typing, key presses, scrolling, dragging and browser calls that muesli can run on the Mac."
trigger_phrases:
  - "computer use actions"
  - "computer use tools"
  - "click and type on my mac"
  - "browser actions for computer use"
version: 1.0.0.0
---

# Computer use actions

## 1. OVERVIEW

The computer use actions are the screen reads, clicks, typing, key presses, scrolling, dragging and browser calls that muesli can run on the Mac.

The planner chooses one action per step from this catalog. A person sees the action happen in the target app.

---

## 2. HOW IT WORKS

`ComputerUseToolRegistry` holds the `definitions` array. Each entry names a tool, describes it, gives its argument schema and records a risk policy and a flag that marks a change. `nativeToolDefinitions` turns the entries into the function definitions that the planner model receives. The catalog covers app and window reads, `launch_app`, `click_element`, `click_point`, `perform_secondary_action`, `set_value`, `edit_text`, `type_text`, `paste_text`, `press_key`, `hotkey`, `scroll` and `drag`. It also carries the browser tab, navigation and page calls. The catalog ends with `finish` and `fail`.

`ComputerUseToolExecutor` runs each call. The `execute` method checks `validationFailure` and `requiresConfirmation` before it dispatches. Element calls resolve an `element_id` or `element_index` from the latest observation. Coordinate calls use the `screenshot_id` of the current screenshot. Text entry activates the named app and can focus the observed element first. Paste writes the text to the clipboard and restores the earlier contents.

`edit_text` is prepared by `ComputerUseTextEditing` before the runtime applies the edit. A coordinate click with no label, a risky target label, `Cmd-Q` or `Cmd-W` and an unsafe URL each need confirmation. The executor returns `needsConfirmation` for those calls before it acts, except that an unsafe URL fails `validationFailure` first and comes back as `unsupported`. The executor does not run `edit_text` itself.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/computer-use-tool-registry.swift` | Shared | line 81: ComputerUseToolRegistry declares each tool, its schema and its risk policy. |
| `native/muesli-native/sources/muesli-native-app/computer-use-executor.swift` | Handler | Performs each tool call against the screen or an accessibility element. |
| `native/muesli-native/sources/muesli-native-app/computer-use-planner-types.swift` | Shared | Defines the tool names, arguments, validation and confirmation rules. |
| `native/muesli-native/sources/muesli-native-app/computer-use-browser-automation.swift` | Shared | Runs the browser tab, navigation and page read calls. |
| `native/muesli-native/sources/muesli-native-app/writing-service.swift` | Shared | Prepares an `edit_text` call from an observed editable field. |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-planner-tests.swift` | Automated test | Checks the tool schemas, the native definitions and the decoded tool calls. |
| `native/muesli-native/tests/muesli-tests/computer-use-executor-tests.swift` | Automated test | Checks paste, scroll, stale element and browser URL behavior. |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/computer-use-tools.md`
- Origin: upstream

Related references:
- [computer-use-agent.md](computer-use-agent.md) - The loop that chooses one action per step.
- [computer-use-browser.md](computer-use-browser.md) - The browser tab, navigation and page calls.
