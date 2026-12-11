---
title: "Theme and appearance"
description: "MuesliTheme holds the colors, fonts and spacing that the screens draw from, with a Light, Dark or Ultra Dark palette."
trigger_phrases:
  - "theme and appearance"
  - "ultra dark"
  - "accent color"
  - "dark mode"
version: 1.0.0.0
---

# Theme and appearance

## 1. OVERVIEW

MuesliTheme holds the colors, fonts and spacing that the screens draw from, with a Light, Dark or Ultra Dark palette.

A user meets it in the "Appearance" pane of the "Settings" screen, where the theme and the accent color are chosen.

---

## 2. HOW IT WORKS

`MuesliTheme` declares named roles instead of raw colors. The background, surface and text roles are built with `Color.adaptive`, and only `surfaceBorder` and `borderStrong` with `Color.adaptiveAlpha`, so one role resolves to its Light or its Dark value when it is drawn. The accent roles come from `MuesliAccentPalette`. Each mode takes its values from one Style Reference in `design-system/styles/`, Granola for Light, Raycast for Dark and Warp for Ultra Dark, and `design-system/styles/mapping.md` maps each token to its role. With no saved accent the accent is the style accent, olive in Light and blue in Dark.

Ultra Dark is the `ultraDark` flag on `MuesliTheme.appearance`. While it is true, every background role and every filled surface role resolves to black or near black, and `surfaceBorder` becomes a translucent white. `accent` becomes white. `toggleAccent` keeps the saved accent so switches stay readable. `applyAppThemeAppearance` reads `appearanceMode` from the configuration, sets that flag and sets `NSApp.appearance` from `AppAppearanceMode.appearanceName`.

`AppAppearanceMode` holds the choices "Light", "Follow System", "Dark" and "Ultra Dark". The "Appearance" pane shows them through the `appearance` setting and stores an accent preset through `accent_color`. `MuesliTheme.font` and the helpers `title1`, `headline`, `body`, `caption` and `metadata` return Nunito Sans through `AppFonts`. A monospaced request returns the system monospaced font.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-theme.swift` | Shared | line 144: MuesliTheme declares the color, type, spacing and radius roles and the Ultra Dark flag |
| `design-system/styles/mapping.md` | Shared | Maps each Style Reference token to its theme role per mode |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | `AppAppearanceMode` names the modes with their labels and their `NSAppearance` name |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | `appearanceDefinition` publishes the theme choices and keeps Ultra Dark for manual settings |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | `applyAppThemeAppearance` applies the saved mode to the theme and to app level chrome |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Draws the "Appearance" pane with the theme picker and the accent swatches |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-color-roles-tests.swift` | Automated test | Checks the contrast of accent text and accent fills over the theme surfaces and tints |
| `native/muesli-native/tests/muesli-tests/muesli-mode-style-tests.swift` | Automated test | Checks every role against the role map of each mode, text contrast on every surface and the field edge |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/theme.md`
- Origin: fork-changed (mode-style-references)

Related references:
- [settings-window.md](settings-window.md) - The screen that holds the Appearance pane
- [menu-bar-icon.md](menu-bar-icon.md) - The icon setting that sits beside the theme controls
