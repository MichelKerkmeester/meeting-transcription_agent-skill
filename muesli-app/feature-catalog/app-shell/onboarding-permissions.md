---
title: "Onboarding permission gate"
description: "The permission step of onboarding asks for the system access the chosen use case needs and keeps its main button disabled until the access is granted, while the Set up later button ends setup without it."
trigger_phrases:
  - "onboarding permission gate"
  - "permission step"
  - "grant permission"
  - "setup permissions"
version: 1.0.0.0
---

# Onboarding permission gate

## 1. OVERVIEW

The permission step of onboarding asks for the system access the chosen use case needs and keeps its main button disabled until the access is granted, while the Set up later button ends setup without it.

A new user meets it after the model step, or after the shortcut step when the use case has push to talk. A user who resumes a half finished setup meets it again when the access it needs is missing.

---

## 2. HOW IT WORKS

`OnboardingPermissionGate` reads an `OnboardingPermissionSnapshot` and answers whether the chosen use case has what it needs. Dictation needs microphone, accessibility and input monitoring. Voice notes needs microphone and input monitoring. Meetings needs microphone plus system audio through the Core Audio tap. When the tap is off it needs screen recording instead.

The step shows one permission at a time with a title such as "Microphone", "Accessibility", "Input Monitoring" or "System Audio" and a counter that gives the current position and the total number of permissions. The button reads "Grant Permission", then "Waiting for macOS..." or "Open Settings" after the first press. It reads "Granted" once access arrives. Under the "Accessibility" title a second button offers "Use Voice Notes instead" when the chosen use case allows it. A repeating timer keeps the titles in step with the system state. The step advances once the last required permission arrives.

A resumed setup runs `resumeStep` first, which returns the permission step when the requested step lies past it and access is still missing. A use case with push to talk asks for a restart through `confirmPermissionRestart` so the dictation test can run with the new access. The step also states "You can set up permissions later in Settings. Features that need access stay unavailable until you allow them." and offers "Set up later".

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/onboarding-progress.swift` | Shared | line 17: OnboardingPermissionGate answers the per use case requirement checks and the resume step |
| `native/muesli-native/sources/muesli-native-app/onboarding-view.swift` | Handler | Draws the step, requests each permission, polls the system state and advances past the step |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | Presents the restart alert through confirmPermissionRestart and prepares the window before a native prompt |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/onboarding-progress-tests.swift` | Automated test | Checks the requirement checks per use case and the step that `resumeStep` returns |
| `native/muesli-native/tests/muesli-tests/onboarding-flow-tests.swift` | Automated test | Checks the action taken after the step, including the restart path and re-entry |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/onboarding-permissions.md`
- Origin: upstream

Related references:
- [onboarding.md](onboarding.md) - The setup window that holds this step
- [accessibility-guide.md](accessibility-guide.md) - The drag guide shown over System Settings
