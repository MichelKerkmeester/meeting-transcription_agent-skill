---
title: "Theme and appearance"
description: "MuesliTheme holds the colors, fonts and spacing the screens draw from: one achromatic Dark palette, a neutral Mist accent and Inter, all taken from the Raycast Style Reference."
trigger_phrases:
  - "theme and appearance"
  - "dark only"
  - "raycast style"
  - "neutral accent"
  - "inter font"
  - "dark mode"
version: 1.1.0.0
---

# Theme and appearance

## 1. OVERVIEW

MuesliTheme holds the colors, fonts and spacing that the screens draw from, in one Dark palette taken from the Raycast Style Reference. Controls are neutral: primary buttons are Mist with Iron labels, and selection, links, focus and switches are white or gray. Color marks meaning only, such as recording, a status or a destructive action. Text is set in the bundled Inter.

A user meets it on every screen. The "Appearance" pane of the "Settings" screen has no theme choice and no accent choice.

---

## 2. HOW IT WORKS

`MuesliTheme` declares named roles instead of raw colors. Every background, surface, text, semantic and radius role is one fixed Dark value, taken from the Raycast Style Reference in `design-system/styles/raycast/`; `design-system/styles/mapping.md` maps each token to its role and records the contrast.

`MuesliAccentPalette` derives `accent`, `onAccent`, `accentText` and the state shades once from Mist `#E6E6E6`, with Iron `#454647` labels; switches that are on use Ash `#9C9C9D`. Coral `#FF6363` marks recording, live state and destructive actions, and amber, green and blue mark status only; `mapping.md` lists every color with its role. `AppFonts` registers the six bundled Inter faces with tabular figures, and `MuesliTheme` builds every text font from them. `applyAppThemeAppearance` sets `NSApp.appearance` to `MuesliTheme.appKitAppearanceName`, which is `.darkAqua`, so windows, panels, native controls and AppKit chrome stay dark whatever macOS draws.

A configuration that still holds `dark_mode`, `follow_system_appearance` or `ultra_dark_appearance` loads without error, keeps every other setting and is written back without those keys. A configuration that still names one of the removed accent presets under `recording_color_hex` loads the same way and is written back without that key.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/muesli-theme.swift` | Shared | line 141: MuesliTheme declares the fixed Dark color, type, spacing and radius roles, the neutral accent and the status colors; `appKitAppearanceName` is `.darkAqua` |
| `design-system/styles/mapping.md` | Shared | Maps each Raycast Style Reference token to its one Dark theme role and records the contrast |
| `native/muesli-native/sources/muesli-native-app/muesli-accent-palette.swift` | Shared | line 45: MuesliAccentPalette derives the accent fill, label, text and state shades from Mist |
| `native/muesli-native/sources/muesli-native-app/app-fonts.swift` | Shared | line 11: AppFonts registers the bundled Inter faces and turns on tabular figures |
| `native/muesli-native/sources/muesli-native-app/dashboard-root-view.swift` | Shared | line 83: DashboardContentLayout pins the sidebar column to its leading edge behind a hairline |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 2407: applyAppThemeAppearance sets `NSApp.appearance` to `MuesliTheme.appKitAppearanceName` |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | line 2669: settingsSection draws the "Appearance" pane with no theme or accent picker |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/muesli-color-roles-tests.swift` | Automated test | Checks the contrast of accent text and accent fills over the one Dark set of surfaces and tints |
| `native/muesli-native/tests/muesli-tests/muesli-mode-style-tests.swift` | Automated test | Checks every role against the one-column role map, the field edge and the 1.6 times spacing between text steps |
| `native/muesli-native/tests/muesli-tests/muesli-dark-only-appearance-tests.swift` | Automated test | Checks that an old config loads as Dark with its other settings and that no setting, picker or voice choice offers another appearance |
| `native/muesli-native/tests/muesli-tests/muesli-neutral-accent-tests.swift` | Automated test | Checks that a config naming an old accent preset loads and saves without it, that no accent setting exists, and that the accent roles are gray |
| `native/muesli-native/tests/muesli-tests/muesli-typography-tests.swift` | Automated test | Checks that every weight resolves to a bundled Inter face and that digits keep one width |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/theme.md`
- Origin: fork-changed (mode-style-references)

Related references:
- [settings-window.md](settings-window.md) - The screen that holds the Appearance pane
- [menu-bar-icon.md](menu-bar-icon.md) - The icon setting in the Appearance section
