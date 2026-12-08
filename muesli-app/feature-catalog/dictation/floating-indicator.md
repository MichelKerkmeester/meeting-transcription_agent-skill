---
title: "Floating recording indicator"
description: "A small floating panel shows the dictation state and offers stop and cancel controls while muesli records."
trigger_phrases:
  - "floating recording indicator"
  - "floating indicator"
  - "always show floating indicator"
  - "floating indicator position"
version: 1.0.0.0
---

# Floating recording indicator

## 1. OVERVIEW

A small floating panel shows the dictation state and offers stop and cancel controls while muesli records.

The user meets it as a panel of its own, so a dictation can be stopped or cancelled without returning to the muesli window.

---

## 2. HOW IT WORKS

`FloatingIndicatorController` owns a borderless `InteractiveFloatingPanel` and a `HoverIndicatorView` that tracks the pointer. Entering that view calls `setHovered(true)` and leaving it calls `scheduleHoverExit`. A click on the pill reaches `handleClick`. While a dictation records and no meeting does, a click in the first 30 points cancels the dictation and a click on the rest stops it. An Option-click or a right click calls `handleOptionClick`, which cancels a dictation or discards a meeting.

Dragging moves the panel once the pointer passes `dragThreshold` in `FloatingIndicatorPointerIntent`. When the pointer is released after a drag, `savePosition` sends the new center through `onPositionSaved`.

Three settings shape the panel. "Always show floating indicator" writes `showFloatingIndicator` and then calls `refreshIndicatorVisibility`. "Floating indicator position" writes `indicatorAnchor` and is unavailable while the recording indicator style is notch. "Show shortcut on floating indicator hover" writes `showHotkeyOnFloatingIndicator`. When the notch cannot carry a message, `refreshNotchFeedbackPlacement` moves a loading, warning, success or cursor message from `NotchIndicatorController` into `showLoading`, `showWarning`, `showSuccess` or `showComputerUseCursor`.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/floating-indicator-controller.swift` | Handler | line 269: FloatingIndicatorController owns the panel, the pointer handling and the status messages |
| `native/muesli-native/sources/muesli-native-app/notch-indicator-controller.swift` | Handler | `NotchIndicatorController` holds the notch surface that the floating panel falls back from |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | The `show_floating_indicator` and `indicator_position` definitions write the config and refresh visibility, and `show_hotkey_hover` writes the config |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/notch-indicator-tests.swift` | Automated test | Builds a `FloatingIndicatorController` and checks meeting feedback dismissal and dictation overlap routing |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/floating-indicator.md`
- Origin: upstream

Related references:
- [notch-indicator.md](notch-indicator.md) - Notch recording indicator
- [indicator-style.md](indicator-style.md) - Recording indicator style
