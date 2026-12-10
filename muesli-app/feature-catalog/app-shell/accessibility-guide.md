---
title: "Permission drag guide"
description: "A small floating guide sits over System Settings and shows a draggable row the user can drop into the permission list."
trigger_phrases:
  - "permission drag guide"
  - "drag muesli into accessibility"
  - "system settings guide"
  - "add muesli to the permission list"
version: 1.0.0.0
---

# Permission drag guide

## 1. OVERVIEW

A small floating guide sits over System Settings and shows a draggable row the user can drop into the permission list.

A user meets it after pressing Grant for "Accessibility", "Input Monitoring" or "Screen Recording", in onboarding or in Settings.

---

## 2. HOW IT WORKS

The onboarding permission step calls `beginSystemPermissionGuide`. `FeaturePermission.openSettings` asks the guide controller directly. Both reach `AccessibilityPermissionGuideController.showWhenSystemSettingsIsAvailable`. A borderless panel then carries an instruction such as "Drag this row up into this list" and a second panel carries the draggable row with the app icon and name.

`AccessibilityPermissionGuideDropPolicy` treats a drop as an attempt only when the drag ends inside the permission list region of the frontmost System Settings window. The guide then shows the title from `AccessibilityPermissionGuideCopy.attemptedDropTitle` with the detail "If it appears above, turn on its switch". `shouldRestoreDragSource` brings the row back when muesli comes forward. It also brings the row back after `attemptedDropRetryWindow` while the access is still missing.

The controller reads the permission state every `permissionCheckInterval` and dismisses the guide once access exists. The setup window stays mounted behind System Settings. `applySystemSettingsGuidePresentation` hides it while a usable guide is on screen.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/accessibility-permission-guide-controller.swift` | Handler | line 119: AccessibilityPermissionGuideCopy holds the title and the detail shown after an attempted drop |
| `native/muesli-native/sources/muesli-native-app/interaction-permission-monitor.swift` | Shared | `FeaturePermission` maps a permission to its guide and starts the guide before System Settings opens |
| `native/muesli-native/sources/muesli-native-app/onboarding-window-controller.swift` | Handler | `applySystemSettingsGuidePresentation` hides, restores or activates the setup window around the guide |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `beginSystemPermissionGuide` and `dismissSystemPermissionGuide` forward the request to the guide controller |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/accessibility-permission-guide-tests.swift` | Automated test | Checks the panel layout, the drop region test and the text shown after an attempted drop |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/accessibility-guide.md`
- Origin: upstream

Related references:
- [permissions.md](permissions.md) - The Settings rows that start the guide
- [onboarding-permissions.md](onboarding-permissions.md) - The setup step that starts the guide
