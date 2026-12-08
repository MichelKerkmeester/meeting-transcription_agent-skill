---
title: "Onboarding"
description: "A step by step window collects the name, the use case, the model, the permissions and, for a use case with push to talk, the shortcut before the dashboard opens for the first time."
trigger_phrases:
  - "onboarding"
  - "welcome to muesli"
  - "first run setup"
  - "setup window"
version: 1.0.0.0
---

# Onboarding

## 1. OVERVIEW

A step by step window collects the name, the use case, the model, the permissions and, for a use case with push to talk, the shortcut before the dashboard opens for the first time.

A new user meets this window on the first launch. A user meets it again whenever a dashboard window is requested while setup is unfinished.

---

## 2. HOW IT WORKS

While `config.hasCompletedOnboarding` is false the app opens the "Welcome to muesli" window instead of the dashboard. The welcome step asks for a name and records the use case through the cards "Voice Notes", "Dictation", "Meetings" or "Everything". `OnboardingFlow.orderedSteps` builds the remaining steps from that choice, so a meetings user also sees the summary and calendar steps. The permission step asks for the paste permission only when the use case includes dictation.

Each step fills the window. The model step is "Choose your transcription model", the shortcut step is "Dictation Shortcut" and the calendar step is "Bring your meetings into muesli". The bottom bar shows one dot per step and offers "Back" from the second step on, except on the dictation test once the test has succeeded. The primary button changes with the step: "Continue", "Download & Continue" or "Finish". Some steps add a second button: "Skip", "Set up later" or "Not now".

Finishing calls `OnboardingProgress.clear`, then `completeOnboarding` on the controller. That method writes the name, the backend, the hotkey, the use case and any summary key into the configuration, starts the monitors that setup deferred and opens the dashboard on the Timeline tab. A model that is still downloading continues in the background through `continueModelPreparationAfterOnboarding`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/onboarding-view.swift` | Handler | line 9: OnboardingView declares every step view, the use case cards and the button that finishes setup |
| `native/muesli-native/sources/muesli-native-app/onboarding-window-controller.swift` | Handler | Builds the window, hides the title bar and hands the view the saved progress |
| `native/muesli-native/sources/muesli-native-app/onboarding-flow.swift` | Shared | `OnboardingFlow` orders the steps per use case and normalizes a resumed step |
| `native/muesli-native/sources/muesli-native-app/onboarding-progress.swift` | Shared | `OnboardingProgress` writes and reads the resume file and clears it at the end |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `showOnboarding` presents the window and `completeOnboarding` saves the choices and opens the dashboard |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/onboarding-flow-tests.swift` | Automated test | Checks the step order per use case, the resume step and the completion tab |
| `native/muesli-native/tests/muesli-tests/onboarding-progress-tests.swift` | Automated test | Decodes saved progress and checks the resolved language and model fields |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/onboarding.md`
- Origin: upstream

Related references:
- [onboarding-permissions.md](onboarding-permissions.md) - The permission step inside the window
- [permissions.md](permissions.md) - The same permissions later in Settings
