---
title: "Muesli component reference"
description: "The 27 shared visual parts of the Muesli main window, each with its source file, its inputs, its gallery states and the style roles it reads, in the one Dark appearance."
trigger_phrases:
  - "muesli components"
  - "muesli component pictures"
  - "muesli design system pictures"
importance_tier: "normal"
contextType: "reference"
version: 1.0.0.0
---

# Component reference

Head: c0cfee822dee559a185ea75f14206da93b5195f9
tree: that commit plus the Dark-only change (Light, Follow System and Ultra Dark removed; Dark aligned with the Raycast Style Reference), which sits uncommitted beside these pictures; the app code was built and signed to a staging folder, not installed
app: Muesli 0.8.6 (the fork), drawn in the test host at 100 percent zoom, 1x pixels
installed: not this tree: /Applications/Muesli.app is the build of 238dac2, which still has the three removed modes, so these pictures show the Dark-only change before it is installed
taken: 2026-12-11, one run from 12:45 to 12:50 UTC
font: Inter, bundled with the app; SF Symbols for glyphs
window: skipped

Each picture is one gallery of a shared part of the main window: every state the part takes from its inputs, with the state's name in the left column. The galleries are drawn by the same render suite and run as the screens, 27 of them in the one Dark appearance. Hover, press and keyboard focus are state the part keeps to itself, so a gallery shows the resting and disabled looks and, for the field, the focused look its `isFocused` input draws.

The File column is relative to the repository root. Inputs are the arguments a caller passes. Roles are the `MuesliTheme` style roles the part reads, as `muesli-app/design-system/README.md` names them.

| # | Gallery | Component | File | Inputs | States | Roles | Picture |
|---|---|---|---|---|---|---|---|
| 1 | buttons | MuesliButtonStyle | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-control-styles.swift` | kind, shape, bordered, compresses | Every button kind, enabled and disabled | accent, onAccent, recordingFill, onRecordingFill, surfacePrimary, backgroundRaised, accentText, destructiveText, borderStrong | [dark](./dark/buttons.png) |
| 2 | button-shapes | MuesliControlShape | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-control-styles.swift` | shape: rounded, capsule, circle; compresses | Button shapes: rounded, capsule, circle | surfacePrimary, borderStrong, accent | [dark](./dark/button-shapes.png) |
| 3 | text-button | MuesliTextButton | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-control-styles.swift` | title, font, color | Text-only action | textSecondary, accentText | [dark](./dark/text-button.png) |
| 4 | field | muesliField | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-control-styles.swift` | placeholder, value, isFocused, isInvalid, leadingSymbol, trailingAligned | Text field: placeholder, value, focused, invalid, with a symbol | backgroundRaised, borderStrong, accentText, destructiveText, textPlaceholder, textPrimary | [dark](./dark/field.png) |
| 5 | switch | Toggle (switch style) | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-theme.swift` | isOn, enabled, control size | Switches: on, off, disabled on and off | toggleAccent | [dark](./dark/switch.png) |
| 6 | segmented-switch | MuesliSegmentedSwitch | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-segmented-switch.swift` | options, selection, selectedKind, size, symbol | Segmented switch: regular, compact, with symbols, tinted, disabled | surfacePrimary, accent, onAccent, accentText | [dark](./dark/segmented-switch.png) |
| 7 | badge | MuesliBadge | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-control-styles.swift` | text, tone, monospaced, symbol | Badges in every tone, with a symbol and monospaced | accentText, successText, warningText, destructiveText, textSecondary, surfacePrimary | [dark](./dark/badge.png) |
| 8 | chip | Filter chip (tinted or quiet capsule button) | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-control-styles.swift` | on or off | Filter chips on and off | accent tint, accentText, textSecondary | [dark](./dark/chip.png) |
| 9 | new-feature-badges | NewFeatureBadge, SyncOriginBadge | `muesli-app/native/muesli-native/sources/muesli-native-app/new-feature-badge.swift`, `muesli-app/native/muesli-native/sources/muesli-native-app/sync-origin-display.swift` | feature; label | The gray New tag and sync-origin badges | textPrimary, surfacePrimary, textSecondary | [dark](./dark/new-feature-badges.png) |
| 10 | card | muesliCard, PeopleCard | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-control-styles.swift`, `muesli-app/native/muesli-native/sources/muesli-native-app/people-view.swift` | inset, content | Card chrome, default and tight inset | backgroundRaised, surfaceBorder, cornerMedium | [dark](./dark/card.png) |
| 11 | empty-state | MuesliEmptyState | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-empty-state.swift` | symbol, title, detail, action | Empty state with and without an action | textTertiary, textPrimary, textSecondary | [dark](./dark/empty-state.png) |
| 12 | page-header | PageTitle, PageHeader | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-theme.swift` | title, subtitle, trailing | Page title and page header with a subtitle and actions | textPrimary, textSecondary | [dark](./dark/page-header.png) |
| 13 | settings-rows | SettingsSectionHeading, SettingsRow, SettingsNote | `muesli-app/native/muesli-native/sources/muesli-native-app/settings-row-layout.swift` | title; label, description, newFeature, control; text, tone | Settings heading, rows with a switch and a menu, and notes in three tones | textSecondary, textPrimary, warningText, destructiveText | [dark](./dark/settings-rows.png) |
| 14 | stats-line | ActivityStatsLine | `muesli-app/native/muesli-native/sources/muesli-native-app/activity-list-layout.swift` | stats, onSelect | The figures of the Timeline header as one line of gray accessories | textSecondary, textTertiary | [dark](./dark/stats-line.png) |
| 15 | meeting-row | MuesliListRow | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | icon, title, accessories, isSelected, onSelect, onActivate | Meeting rows, unselected, selected and with a saved recording | textPrimary, textSecondary, accent tint (selection plate) | [dark](./dark/meeting-row.png) |
| 16 | dictation-row | ActivityRowView, MuesliListRow | `muesli-app/native/muesli-native/sources/muesli-native-app/activity-list-components.swift` | row, entry, isSelected, isExpanded, onSelect, onActivate | Dictation rows of one line, unselected, selected and with an app | textPrimary, textSecondary, textTertiary, accent tint (selection plate) | [dark](./dark/dictation-row.png) |
| 17 | sidebar | SidebarView | `muesli-app/native/muesli-native/sources/muesli-native-app/sidebar-view.swift` | appState, controller, isCollapsed | Sidebar with the Search row, Library, Capture and App headers, Meetings selected and its folder open | backgroundDeep, surfaceSelected, accentText, textTertiary | [dark](./dark/sidebar.png) |
| 18 | player | MeetingRecordingPlayerView | `muesli-app/native/muesli-native/sources/muesli-native-app/meeting-recording-player-view.swift` | recordingPath, playback | Recording player with a synthetic recording | backgroundRaised, accent, textSecondary | [dark](./dark/player.png) |
| 19 | transcript-bubbles | TranscriptChatBubble | `muesli-app/native/muesli-native/sources/muesli-native-app/meeting-detail-view.swift` | message, speakerNames, startsTurn, playback | Transcript lines for you and another speaker | textPrimary, textSecondary, accentText | [dark](./dark/transcript-bubbles.png) |
| 20 | live-transcript-bubbles | LiveTranscriptBubble | `muesli-app/native/muesli-native/sources/muesli-native-app/live-transcript-view.swift` | speaker, timestamp, lines, isUser, isPartial | Live transcript lines: final and in progress | textPrimary, textTertiary | [dark](./dark/live-transcript-bubbles.png) |
| 21 | recording-controls | RecordingPauseButton, RecordingControlLabel | `muesli-app/native/muesli-native/sources/muesli-native-app/recording-pause-button.swift` | isPaused; title, systemImage | Pause and resume, stop | recordingFill, onRecordingFill, surfacePrimary | [dark](./dark/recording-controls.png) |
| 22 | preparation-banner | MeetingPreparationBanner | `muesli-app/native/muesli-native/sources/muesli-native-app/meeting-preparation-banner.swift` | status, onCancel | Meeting preparation banner | backgroundRaised, textSecondary | [dark](./dark/preparation-banner.png) |
| 23 | people-parts | PeopleMonogram, PeopleActionLabel, PeopleErrorLine, PeopleErrorNotice | `muesli-app/native/muesli-native/sources/muesli-native-app/people-view.swift` | name, size; title; message | Monograms, action label and error lines | accent tint, destructiveText | [dark](./dark/people-parts.png) |
| 24 | dictionary-parts | DictionarySelectionToggle, DictionaryTagsCell, DictionaryFilterEmptyState | `muesli-app/native/muesli-native/sources/muesli-native-app/dictionary-browser-views.swift` | isOn, label; tags, allTags; onClear | Dictionary selection toggle, tags cell and the filter empty state | accent, borderStrong, textSecondary | [dark](./dark/dictionary-parts.png) |
| 25 | small-parts | SidebarToggleButton, ChatPageModeSwitch, MWaveformIcon, TargetApplicationIconView | `muesli-app/native/muesli-native/sources/muesli-native-app/sidebar-view.swift`, `muesli-app/native/muesli-native/sources/muesli-native-app/chat-terminal-page.swift`, `muesli-app/native/muesli-native/sources/muesli-native-app/m-waveform-icon.swift`, `muesli-app/native/muesli-native/sources/muesli-native-app/target-application-icon-view.swift` | isCollapsed; selection; bar count; appName, bundleIdentifier | Sidebar toggle, chat face switch, waveform mark and app icon | textPrimary, accent | [dark](./dark/small-parts.png) |
| 26 | action-bar | MuesliActionBar, MuesliKeyCap | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | title, detail, toast, notice, primaryLabel, onPrimary, onAsk, onActions | The bottom action bar of a list, with and without a toast, with a notice, and the key caps | backgroundDeep, surfaceBorder, textPrimary, textSecondary, surfacePrimary | [dark](./dark/action-bar.png) |
| 27 | action-panel | MuesliActionPanel | `muesli-app/native/muesli-native/sources/muesli-native-app/muesli-list-components.swift` | pageTitle, sections, selectedID, query, onRun | The action panel: sections, icons, shortcuts and a destructive action | backgroundRaised, borderStrong, textPrimary, textSecondary, destructiveText | [dark](./dark/action-panel.png) |
