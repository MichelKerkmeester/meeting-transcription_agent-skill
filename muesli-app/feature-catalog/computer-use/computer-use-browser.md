---
title: "Browser automation"
description: "Browser automation lists and drives Google Chrome tabs for a computer use run through AppleScript."
trigger_phrases:
  - "browser automation"
  - "chrome tabs in computer use"
  - "page text from chrome"
  - "navigate browser tab"
version: 1.0.0.0
---

# Browser automation

## 1. OVERVIEW

Browser automation lists and drives Google Chrome tabs for a computer use run through AppleScript.

A computer use run reaches these tools when the planner chooses a browser action. The app sends AppleScript to Google Chrome and reads page text with read-only JavaScript.

---

## 2. HOW IT WORKS

### Core behavior

`ComputerUseBrowserAutomation` supports Google Chrome only. Every function that runs a script calls `supportsBrowser` first and returns an unsupported result with "Browser tools currently support Google Chrome only" for any other browser identifier.

`listTabs` reads the title, the URL and the active flag of every tab and returns one line per tab. With no open tab it returns "No browser tabs". `activateTab` selects a tab and brings its window to the front. `openNewTab` opens a tab in the front window. `navigate` writes the address into the requested tab. `navigateScript` falls back to the active tab when the index is out of range and reports "used active tab fallback".

`pageText` returns the body text of the tab. `queryDOM` returns the matched nodes with their text and the requested attributes. Both run read-only JavaScript through Apple Events. A navigation to an address that is not http or https returns "Confirm: unsafe navigation URL" instead of navigating.

### Process and failures

The script runs as an `/usr/bin/osascript` process. Cancelling the task terminates that process and returns a cancelled result. When Chrome blocks JavaScript from Apple Events, the failure reads "Chrome Apple Events JavaScript permission is required for browser page tools".

`ComputerUseToolExecutor` maps `listBrowserTabs`, `activateBrowserTab`, `openNewBrowserTab`, `navigateURL`, `navigateActiveBrowserTab`, `pageGetText` and `pageQueryDOM` to these calls. The tool registry declares each one with its required arguments.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/computer-use-browser-automation.swift` | Handler | line 8: ComputerUseBrowserAutomation runs the Chrome scripts for tabs, navigation and page reads |
| `native/muesli-native/sources/muesli-native-app/computer-use-executor.swift` | Handler | `execute` routes the browser tool names to the automation calls |
| `native/muesli-native/sources/muesli-native-app/computer-use-tool-registry.swift` | Shared | Declares the browser tool definitions and their required arguments |
| `native/muesli-native/sources/muesli-native-app/computer-use-planner-types.swift` | Shared | Declares the browser tool names and the confirmation rule for unsafe addresses |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/computer-use-executor-tests.swift` | Automated test | Drives `listTabs`, `activateTab`, `openNewTab`, `navigate`, `navigateScript`, `pageText` and `queryDOM` through `runAppleScriptForTests` |

---

## 4. SOURCE METADATA

- Group: Computer use
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `computer-use/computer-use-browser.md`
- Origin: upstream

Related references:
- [computer-use-tools.md](computer-use-tools.md) - Computer use actions
- [computer-use-local-planner.md](computer-use-local-planner.md) - On-device planner
