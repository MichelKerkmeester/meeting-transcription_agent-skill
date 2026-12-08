---
title: "Launch at login"
description: "The Launch at login switch registers the app as a login item so macOS starts it when the person logs in."
trigger_phrases:
  - "launch at login"
  - "start app at login"
  - "login item"
  - "open at login"
version: 1.0.0.0
---

# Launch at login

## 1. OVERVIEW

The Launch at login switch registers the app as a login item so macOS starts it when the person logs in.

A person finds the switch in the "General" pane of the "Settings" screen.

---

## 2. HOW IT WORKS

`launch_at_login` is a toggle definition with the label "Launch at login". `setLaunchAtLogin` passes the value to `LaunchAtLoginCoordinator`, stores the returned registration state in `launchAtLoginRegistrationState` and writes the `launchAtLogin` value back to the config.

`SystemLaunchAtLoginManager` reads `SMAppService.mainApp.status`. It calls `register` when the switch turns on and `unregister` when it turns off. A state of `requiresApproval` counts as requested, so the switch stays on while macOS waits for approval. The General pane then shows "Requires approval in System Settings" with an "Open" button that calls `openLaunchAtLoginSettings`.

On startup `reconcileOnStartup` enables the login item when the saved config asks for it and the system reports it off. Otherwise it copies the system state into the config. When the app becomes active while the Settings screen is shown, `refreshLaunchAtLoginState` reads the state again.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/launch-at-login-manager.swift` | Shared | line 34: LaunchAtLoginCoordinator reconciles the saved setting with the system registration state |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Applies the coordinator result to the config and app state |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines the `launch_at_login` toggle with the label "Launch at login" |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the "Launch at login" row and the approval prompt |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores the `launchAtLogin` value |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/launch-at-login-manager-tests.swift` | Automated test | Checks `LaunchAtLoginCoordinator` startup reconciliation, the enable result and the approval state |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/launch-at-login.md`
- Origin: upstream

Related references:
- [settings-window.md](settings-window.md) - The Settings screen that holds the switch
- [dashboard-window.md](dashboard-window.md) - The window that opens on launch when the setting is on
