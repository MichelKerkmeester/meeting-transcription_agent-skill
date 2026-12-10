---
title: "Add the Cotypist input source"
description: "Turning Cotypist on selects its input source and downloads the model when it is missing, with a floating guide in System Settings until the source has been added."
trigger_phrases:
  - "add the cotypist input source"
  - "cotypist setup"
  - "add cotypist in keyboard settings"
  - "cotypist input source"
version: 1.0.0.0
---

# Add the Cotypist input source

## 1. OVERVIEW

Turning Cotypist on selects its input source and downloads the model when it is missing, with a floating guide in System Settings until the source has been added.

The user meets this setup once, from the "Cotypist" section of Settings. macOS keeps the last step, adding the input source, for the user.

---

## 2. HOW IT WORKS

### The switch

"Typeahead suggestions" is the switch. Setting it to "On" calls `setOn`, which downloads the selected model when it is missing and stores the input source in use. It then tries to select `inputModeID`. When that works the state is `on`. When it fails the state is `addingInputSource`, Muesli opens System Settings and shows a panel titled "Turn on Cotypist" beside the settings window.

The panel does not take focus, follows the settings window and closes when setup completes. `CotypistSetupGuideLayout` places it with `frame` on the right of the window, then on the left, then in the corner when neither side has room. `retrySelection` runs every `retryInterval`. The first success turns Cotypist on. After `reloginHintAfter` the panel warns that macOS can list a new input source only after a log out and back in. `giveUpAfter` ends the wait. Turning the switch off selects the previous input source or falls back to an ASCII-capable keyboard layout.

### The input source and the model

`installInputSource` copies the bundled helper into the user's `Library/Input Methods` folder and calls `TISRegisterInputSource` on the copy. It registers the copy only when that copy's signature satisfies the designated requirement of the embedded helper, so a foreign or edited bundle at that path is never registered.

While the model is not ready the section shows its size or what went wrong, with a "Download" button when the files are missing. The transfer runs through `ModelDownloadCoordinator` with progress. "Models" opens the model list at the Cotypist category. A model other than the selected one can be deleted from that list.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/cotypist-setup.swift` | Handler | line 16: CotypistSetup selects the input source, retries the selection and downloads the model |
| `native/muesli-native/sources/muesli-native-app/cotypist-service.swift` | Handler | line 93: installInputSource copies the bundled helper and registers the copy |
| `native/muesli-native/sources/muesli-native-app/cotypist-setup-guide-controller.swift` | Handler | line 11: CotypistSetupGuideLayout places the guide panel beside the System Settings window |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Draws the switch, the "Show setup guide" button and the model row |
| `native/muesli-native/sources/muesli-native-app/models-view.swift` | Handler | Downloads, pauses and deletes the typeahead models in the model list |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Declares `cotypist_enabled` so the switch and voice share one validated setter |
| `native/muesli-native/sources/muesli-native-app/cotypist-engine.swift` | Shared | Declares each `CotypistModel` with its revision, its files and `isDownloaded` |
| `native/muesli-native/sources/muesli-core/model-download-coordinator.swift` | Shared | Downloads the model files and reports progress |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/cotypist-history-tests.swift` | Automated test | Checks that a build without the helper refuses the Cotypist settings the test lists and starts no download |
| `native/muesli-native/tests/muesli-tests/cotypist-setup-guide-layout-tests.swift` | Automated test | Checks where the guide panel sits beside the settings window |

---

## 4. SOURCE METADATA

- Group: Typing suggestions
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `typing-suggestions/cotypist-setup.md`
- Origin: upstream

Related references:
- [cotypist-suggestions.md](cotypist-suggestions.md) - What the input source shows once it is active
- [cotypist-engine.md](cotypist-engine.md) - The model that the download brings in
