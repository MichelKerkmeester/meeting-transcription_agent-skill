---
title: "Theme and appearance"
description: "MuesliTheme holds the colors, fonts and spacing the screens draw from, one Dark palette taken from the Raycast Style Reference."
trigger_phrases:
  - "theme and appearance"
  - "dark only"
  - "raycast style"
  - "accent color"
  - "dark mode"
version: 1.0.0.0
---

# Theme and appearance

## 1. OVERVIEW

MuesliTheme holds the colors, fonts and spacing that the screens draw from, in one Dark palette taken from the Raycast Style Reference.

A user meets it in the "Appearance" pane of the "Settings" screen, where the accent color is chosen. There is no theme choice.

---

## 2. HOW IT WORKS

`MuesliTheme` declares named roles instead of raw colors. Every background, surface, text, semantic and radius role is one fixed Dark value, taken from the Raycast Style Reference in `design-system/styles/raycast/`; `design-system/styles/mapping.md` maps each token to its role and records the contrast.

`MuesliAccentPalette` derives `accent`, `onAccent`, `accentText` and the state shades from the saved accent, so the default is Electric Sky `#63A1FF`. `applyAppThemeAppearance` sets `NSApp.appearance` to `MuesliTheme.appKitAppearanceName`, which is `.darkAqua`, so windows, panels, native controls and AppKit chrome stay dark whatever macOS draws.

A configuration that still holds `dark_mode`, `follow_system_appearance` or `ultra_dark_appearance` loads without error, keeps every other setting and is written back without those keys.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-theme.swift` | Shared | line 139: MuesliTheme declares the fixed Dark color, type, spacing and radius roles, `appKitAppearanceName` is `.darkAqua`, and no Ultra Dark flag remains |
| `design-system/styles/mapping.md` | Shared | Maps each Raycast Style Reference token to its one Dark theme role and records the contrast |
| `native/muesli-native/sources/muesli-native-app/muesli-accent-palette.swift` | Shared | line 45: MuesliAccentPalette derives the accent fill, label, text and state shades from the saved accent |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 2411: applyAppThemeAppearance sets `NSApp.appearance` to `MuesliTheme.appKitAppearanceName` |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 2669: settingsSection draws the "Appearance" pane with the accent swatches and no theme picker |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-color-roles-tests.swift` | Automated test | Checks the contrast of accent text and accent fills over the one Dark set of surfaces and tints |
| `native/muesli-native/tests/muesli-tests/muesli-mode-style-tests.swift` | Automated test | Checks every role against the one-column role map, the field edge and the 1.6 times spacing between text steps |
| `native/muesli-native/tests/muesli-tests/muesli-dark-only-appearance-tests.swift` | Automated test | Checks that an old config loads as Dark with its other settings and that no setting, picker or voice choice offers another appearance |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/theme.md`
- Origin: fork-changed (mode-style-references)

Related references:
- [settings-window.md](settings-window.md) - The screen that holds the Appearance pane
- [menu-bar-icon.md](menu-bar-icon.md) - The icon setting that sits beside the accent controls
