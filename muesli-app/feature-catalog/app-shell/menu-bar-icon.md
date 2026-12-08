---
title: "Menu bar icon"
description: "A setting chooses the symbol that the app draws in the menu bar and in the idle floating indicator."
trigger_phrases:
  - "menu bar icon"
  - "change menu bar icon"
  - "menu bar symbol"
  - "menu_icon setting"
version: 1.0.0.0
---

# Menu bar icon

## 1. OVERVIEW

A setting chooses the symbol that the app draws in the menu bar and in the idle floating indicator.

A person changes it on the "Settings" screen in the "Appearance" pane, under "Menu bar icon".

---

## 2. HOW IT WORKS

`MenuBarIconRenderer.options` holds the available ids and labels. The `muesli` choice draws the mark from the canonical app icon. `loadCanonicalMarkMask` crops the `canonicalMarkSourceRect` region, turns the blue waveform into a template mask and the renderer draws it at a fixed size. When the mask is unavailable, the renderer falls back to the bundled `menu_m_template` image or the `waveform` symbol.

Every other choice builds an `NSImage` from an SF Symbol. The returned image is a template image in both paths. `statusTitle` builds the text beside the image from the dictation hotkey cue and an optional detail string.

`menu_icon` is a text menu built from `MenuBarIconRenderer.options` and it writes `menuBarIcon` in the app config. `StatusBarController` calls `MenuBarIconRenderer.make` when it builds the status item and when `refreshIcon` runs after a config change. The floating indicator uses the same image for its idle state.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/menu-bar-icon-renderer.swift` | Shared | line 8: MenuBarIconRenderer lists the icon choices and draws the menu bar image |
| `native/muesli-native/sources/muesli-native-app/status-bar-controller.swift` | Handler | Applies the rendered image to the status item and refreshes it |
| `native/muesli-native/sources/muesli-native-app/floating-indicator-controller.swift` | Handler | Uses the rendered image for the idle floating indicator |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Shared | Defines `menu_icon` as a menu over `MenuBarIconRenderer.options` |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores the choice in `menuBarIcon` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/appearance-effects-tests.swift` | Automated test | Checks `MenuBarIconRenderer.make`, the canonical mark and the status title |

---

## 4. SOURCE METADATA

- Group: App shell
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `app-shell/menu-bar-icon.md`
- Origin: upstream

Related references:
- [menu-bar-menu.md](menu-bar-menu.md) - The menu that the icon opens
- [settings-window.md](settings-window.md) - Where the icon is chosen
