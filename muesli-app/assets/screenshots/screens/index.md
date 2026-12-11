---
title: "Muesli screen captures"
description: "Every page, sheet and floating surface of the installed Muesli build, drawn from invented fixture data in Light, Dark and Ultra Dark, with the commit, the build and the time they were taken."
trigger_phrases:
  - "muesli screen captures"
  - "muesli screenshots"
  - "muesli app screenshots"
importance_tier: "normal"
contextType: "reference"
version: 1.0.0.0
---

# Muesli screen captures

Head: cb139410c6fb39f3cc81d9cf44448a3817fd17b4
tree: that commit plus the mode restyle (Light from Granola, Dark from Raycast, Ultra Dark from Warp), which sits uncommitted beside these pictures; the app code was built and signed to a staging folder, not installed
app: Muesli 0.8.6 (the fork), drawn in the test host at 100 percent zoom, 1x pixels
installed: not this tree: /Applications/Muesli.app is still Muesli 0.8.6 from 86611c6, as references/history-and-open-items.md records, so these pictures show the restyle before it is installed
taken: 2026-12-11, one run from 09:25 to 09:38 UTC
font: Nunito Sans, bundled with the app; SF Symbols for glyphs
window: skipped

This set shows the tree named above, with the three appearance modes restyled from the Style References in `muesli-app/design-system/styles/`. That tree is not installed yet. It holds 66 screen states in each of Light, Dark and Ultra Dark. Light and Dark set the window's appearance, and Ultra Dark sets the app's own Ultra Dark flag over the dark appearance, as Settings, Appearance does. The [contact sheet](./contact-sheet.html) shows every published picture on one page, the screens and the components of all three themes.

Every picture is drawn from code by the render suite `ScreenshotReferenceRenderTests`, in `muesli-app/native/muesli-native/tests/muesli-tests/screenshot-reference-render-tests.swift`. It hosts each view in a borderless window with the theme's appearance, over a temporary store and config seeded with invented meetings, people, dictations and dictionary words, and keeps the first render that repeats pixel for pixel. No window of the running app was captured, so no real meeting, person or setting appears. The suite refuses to run while the home folder is the real one, so a view that scans the home folder reads an empty temporary home instead. It is off in the normal gate and runs only with `MUESLI_SCREENSHOT_RENDER=1`.

To redraw the pictures, run this from the system folder. It writes `screens/<theme>/`, `components/<theme>/` and a `manifest.tsv` into this folder:

```bash
H=$(mktemp -d); C="$HOME/Library/Caches/muesli-fork"
rsync -a --delete --filter='P native/muesli-native/local-vqe/lib/' --exclude=/fork/ muesli-app/ "$C/src/" \
  && CFFIXED_USER_HOME="$H" MUESLI_SCREENSHOT_RENDER=1 MUESLI_SCREENSHOT_ROOT="$PWD/muesli-app/assets/screenshots" \
     swift test --package-path "$C/src/native/muesli-native" --scratch-path "$C/spm/test" --filter ScreenshotReferenceRenderTests
```

The two index files and the contact sheet are written from that manifest by `build_index.py`, which the change that added this set keeps in its spec folder (`specs/personal/muesli/010-app-fork-improvements/037-screenshot-reference/scratch/build_index.py`, gitignored with the personal specs, with a copy beside the restyle's own spec folder), and `check_set.py` beside it checks the links, the counts and that no picture is blank. The manifest is moved out of this folder after that.

Folders: `light/`, `dark/` and `ultra-dark/`, one picture per state in each. Main window pages are 1225 by 800 points, the size the UI build checked its pages at. A name ending in `-full` is the same state drawn at the page's whole height, so a long page shows in one picture. Sheets and floating surfaces are drawn at their own size.

The fixtures carry fixed dates in October 2025, so the lists group by those days and the Insights heatmap, which counts back from today, stays empty. The Coming Up events count from the moment of the run, so their times move with it. The About page reads the version from the app bundle; the test host has none, so it shows its fallback `v0.2.0` where the installed app shows 0.8.6. The permission rows of Settings, General and the onboarding permission step show the access macOS gives the test process, not the app's own grants. The Welcome step shows a plain folder icon because the test host has no app icon.

A picture marked moving in the table never drew the same pixels twice in a row, for example because a spinner turns, so it shows one frame of the motion. This set has 0 such picture(s).

| Shot | State | Size | Moving | Light | Dark | Ultra Dark |
|---|---|---|---|---|---|---|
| 01-meetings-list | Meetings list with eight meetings, one recording, and a folder | 1225x800 | - | [light](./light/01-meetings-list.png) | [dark](./dark/01-meetings-list.png) | [ultra-dark](./ultra-dark/01-meetings-list.png) |
| 02-meetings-coming-up | Meetings list with calendar events under Coming Up; their times count from the run | 1225x800 | - | [light](./light/02-meetings-coming-up.png) | [dark](./dark/02-meetings-coming-up.png) | [ultra-dark](./ultra-dark/02-meetings-coming-up.png) |
| 03-meetings-empty | Meetings list with no meetings | 1225x800 | - | [light](./light/03-meetings-empty.png) | [dark](./dark/03-meetings-empty.png) | [ultra-dark](./ultra-dark/03-meetings-empty.png) |
| 04-meeting-notes | A finished meeting open on its notes | 1225x800 | - | [light](./light/04-meeting-notes.png) | [dark](./dark/04-meeting-notes.png) | [ultra-dark](./ultra-dark/04-meeting-notes.png) |
| 05-meeting-transcript | A finished meeting with no notes, open on its transcript | 1225x800 | - | [light](./light/05-meeting-transcript.png) | [dark](./dark/05-meeting-transcript.png) | [ultra-dark](./ultra-dark/05-meeting-transcript.png) |
| 06-meeting-player | A finished meeting with a saved recording and its player | 1225x800 | - | [light](./light/06-meeting-player.png) | [dark](./dark/06-meeting-player.png) | [ultra-dark](./ultra-dark/06-meeting-player.png) |
| 07-meeting-recording-side-by-side | A meeting recording live, notes and live transcript side by side | 1225x800 | - | [light](./light/07-meeting-recording-side-by-side.png) | [dark](./dark/07-meeting-recording-side-by-side.png) | [ultra-dark](./ultra-dark/07-meeting-recording-side-by-side.png) |
| 08-meeting-recording-narrow | A meeting recording live in a narrow window, one pane with the Notes and Live switch | 860x760 | - | [light](./light/08-meeting-recording-narrow.png) | [dark](./dark/08-meeting-recording-narrow.png) | [ultra-dark](./ultra-dark/08-meeting-recording-narrow.png) |
| 09-meeting-recording-paused | A meeting recording, paused | 1225x800 | - | [light](./light/09-meeting-recording-paused.png) | [dark](./dark/09-meeting-recording-paused.png) | [ultra-dark](./ultra-dark/09-meeting-recording-paused.png) |
| 10-meeting-processing | A meeting that stopped recording and is being processed | 1225x800 | - | [light](./light/10-meeting-processing.png) | [dark](./dark/10-meeting-processing.png) | [ultra-dark](./ultra-dark/10-meeting-processing.png) |
| 11-search-results | Search typed in the main window, the meetings and dictations that match | 1225x800 | - | [light](./light/11-search-results.png) | [dark](./dark/11-search-results.png) | [ultra-dark](./ultra-dark/11-search-results.png) |
| 12-people | People page with three people, two with confirmed voices | 1225x800 | - | [light](./light/12-people.png) | [dark](./dark/12-people.png) | [ultra-dark](./ultra-dark/12-people.png) |
| 12-people-full | People page with three people, two with confirmed voices, the whole page | 1225x1130 | - | [light](./light/12-people-full.png) | [dark](./dark/12-people-full.png) | [ultra-dark](./ultra-dark/12-people-full.png) |
| 13-people-empty | People page with nobody yet | 1225x800 | - | [light](./light/13-people-empty.png) | [dark](./dark/13-people-empty.png) | [ultra-dark](./ultra-dark/13-people-empty.png) |
| 14-timeline | Timeline with dictations and meetings by day | 1225x800 | - | [light](./light/14-timeline.png) | [dark](./dark/14-timeline.png) | [ultra-dark](./ultra-dark/14-timeline.png) |
| 15-dictations | Dictations page with eight dictations | 1225x800 | - | [light](./light/15-dictations.png) | [dark](./dark/15-dictations.png) | [ultra-dark](./ultra-dark/15-dictations.png) |
| 16-dictations-empty | Dictations page with none yet | 1225x800 | - | [light](./light/16-dictations-empty.png) | [dark](./dark/16-dictations-empty.png) | [ultra-dark](./ultra-dark/16-dictations-empty.png) |
| 17-dictionary | Dictionary with six words, replacements and tags | 1225x800 | - | [light](./light/17-dictionary.png) | [dark](./dark/17-dictionary.png) | [ultra-dark](./ultra-dark/17-dictionary.png) |
| 18-dictionary-empty | Dictionary with no words | 1225x800 | - | [light](./light/18-dictionary-empty.png) | [dark](./dark/18-dictionary-empty.png) | [ultra-dark](./ultra-dark/18-dictionary-empty.png) |
| 19-chat | Chat page, Chat face with no conversation yet | 1225x800 | - | [light](./light/19-chat.png) | [dark](./dark/19-chat.png) | [ultra-dark](./ultra-dark/19-chat.png) |
| 20-chat-terminal | Chat page, Terminal face before Start | 1225x800 | - | [light](./light/20-chat-terminal.png) | [dark](./dark/20-chat-terminal.png) | [ultra-dark](./ultra-dark/20-chat-terminal.png) |
| 21-insights | Insights page | 1225x800 | - | [light](./light/21-insights.png) | [dark](./dark/21-insights.png) | [ultra-dark](./ultra-dark/21-insights.png) |
| 21-insights-full | Insights page, the whole page | 1225x1790 | - | [light](./light/21-insights-full.png) | [dark](./dark/21-insights-full.png) | [ultra-dark](./ultra-dark/21-insights-full.png) |
| 22-shortcuts | Shortcuts page | 1225x800 | - | [light](./light/22-shortcuts.png) | [dark](./dark/22-shortcuts.png) | [ultra-dark](./ultra-dark/22-shortcuts.png) |
| 22-shortcuts-full | Shortcuts page, the whole page | 1225x1140 | - | [light](./light/22-shortcuts-full.png) | [dark](./dark/22-shortcuts-full.png) | [ultra-dark](./ultra-dark/22-shortcuts-full.png) |
| 23-about | About page | 1225x800 | - | [light](./light/23-about.png) | [dark](./dark/23-about.png) | [ultra-dark](./ultra-dark/23-about.png) |
| 23-about-full | About page, the whole page | 1225x1430 | - | [light](./light/23-about-full.png) | [dark](./dark/23-about-full.png) | [ultra-dark](./ultra-dark/23-about-full.png) |
| 24-time-turner | Time Turner page, experimental and off | 1225x800 | - | [light](./light/24-time-turner.png) | [dark](./dark/24-time-turner.png) | [ultra-dark](./ultra-dark/24-time-turner.png) |
| 25-vidshots | Vidshots page, experimental, none yet | 1225x800 | - | [light](./light/25-vidshots.png) | [dark](./dark/25-vidshots.png) | [ultra-dark](./ultra-dark/25-vidshots.png) |
| 26-settings-general | Settings, General section | 1225x800 | - | [light](./light/26-settings-general.png) | [dark](./dark/26-settings-general.png) | [ultra-dark](./ultra-dark/26-settings-general.png) |
| 26-settings-general-full | Settings, General section, the whole page | 1225x1320 | - | [light](./light/26-settings-general-full.png) | [dark](./dark/26-settings-general-full.png) | [ultra-dark](./ultra-dark/26-settings-general-full.png) |
| 27-settings-dictation | Settings, Dictations section | 1225x800 | - | [light](./light/27-settings-dictation.png) | [dark](./dark/27-settings-dictation.png) | [ultra-dark](./ultra-dark/27-settings-dictation.png) |
| 27-settings-dictation-full | Settings, Dictations section, the whole page | 1225x1180 | - | [light](./light/27-settings-dictation-full.png) | [dark](./dark/27-settings-dictation-full.png) | [ultra-dark](./ultra-dark/27-settings-dictation-full.png) |
| 28-settings-meetings | Settings, Meetings section | 1225x800 | - | [light](./light/28-settings-meetings.png) | [dark](./dark/28-settings-meetings.png) | [ultra-dark](./ultra-dark/28-settings-meetings.png) |
| 28-settings-meetings-full | Settings, Meetings section, the whole page | 1225x2550 | - | [light](./light/28-settings-meetings-full.png) | [dark](./dark/28-settings-meetings-full.png) | [ultra-dark](./ultra-dark/28-settings-meetings-full.png) |
| 29-settings-appearance | Settings, Appearance section | 1225x800 | - | [light](./light/29-settings-appearance.png) | [dark](./dark/29-settings-appearance.png) | [ultra-dark](./ultra-dark/29-settings-appearance.png) |
| 29-settings-appearance-full | Settings, Appearance section, the whole page | 1225x1000 | - | [light](./light/29-settings-appearance-full.png) | [dark](./dark/29-settings-appearance-full.png) | [ultra-dark](./ultra-dark/29-settings-appearance-full.png) |
| 30-settings-experimental | Settings, Experimental section | 1225x800 | - | [light](./light/30-settings-experimental.png) | [dark](./dark/30-settings-experimental.png) | [ultra-dark](./ultra-dark/30-settings-experimental.png) |
| 30-settings-experimental-full | Settings, Experimental section, the whole page | 1225x1090 | - | [light](./light/30-settings-experimental-full.png) | [dark](./dark/30-settings-experimental-full.png) | [ultra-dark](./ultra-dark/30-settings-experimental-full.png) |
| 31-models-dictation | Models page, Dictation category | 1225x800 | - | [light](./light/31-models-dictation.png) | [dark](./dark/31-models-dictation.png) | [ultra-dark](./ultra-dark/31-models-dictation.png) |
| 31-models-dictation-full | Models page, Dictation category, the whole page | 1225x1900 | - | [light](./light/31-models-dictation-full.png) | [dark](./dark/31-models-dictation-full.png) | [ultra-dark](./ultra-dark/31-models-dictation-full.png) |
| 32-models-streaming | Models page, Live Meetings category | 1225x800 | - | [light](./light/32-models-streaming.png) | [dark](./dark/32-models-streaming.png) | [ultra-dark](./ultra-dark/32-models-streaming.png) |
| 33-models-postprocessing | Models page, Cleanup category | 1225x800 | - | [light](./light/33-models-postprocessing.png) | [dark](./dark/33-models-postprocessing.png) | [ultra-dark](./ultra-dark/33-models-postprocessing.png) |
| 33-models-postprocessing-full | Models page, Cleanup category, the whole page | 1225x1240 | - | [light](./light/33-models-postprocessing-full.png) | [dark](./dark/33-models-postprocessing-full.png) | [ultra-dark](./ultra-dark/33-models-postprocessing-full.png) |
| 34-models-quill | Models page, Quill category | 1225x800 | - | [light](./light/34-models-quill.png) | [dark](./dark/34-models-quill.png) | [ultra-dark](./ultra-dark/34-models-quill.png) |
| 35-models-cotypist | Models page, Cotypist category | 1225x800 | - | [light](./light/35-models-cotypist.png) | [dark](./dark/35-models-cotypist.png) | [ultra-dark](./ultra-dark/35-models-cotypist.png) |
| 36-onboarding-welcome | Onboarding, step 1 of 7 (welcome), for dictation and meetings | 640x520 | - | [light](./light/36-onboarding-welcome.png) | [dark](./dark/36-onboarding-welcome.png) | [ultra-dark](./ultra-dark/36-onboarding-welcome.png) |
| 37-onboarding-model | Onboarding, step 2 of 7 (model), for dictation and meetings | 640x520 | - | [light](./light/37-onboarding-model.png) | [dark](./dark/37-onboarding-model.png) | [ultra-dark](./ultra-dark/37-onboarding-model.png) |
| 38-onboarding-hotkey | Onboarding, step 3 of 7 (hotkey), for dictation and meetings | 640x520 | - | [light](./light/38-onboarding-hotkey.png) | [dark](./dark/38-onboarding-hotkey.png) | [ultra-dark](./ultra-dark/38-onboarding-hotkey.png) |
| 39-onboarding-permissions | Onboarding, step 4 of 7 (permissions), for dictation and meetings | 640x520 | - | [light](./light/39-onboarding-permissions.png) | [dark](./dark/39-onboarding-permissions.png) | [ultra-dark](./ultra-dark/39-onboarding-permissions.png) |
| 40-sheet-meeting-templates | Meeting templates sheet, no custom template yet | 760x520 | - | [light](./light/40-sheet-meeting-templates.png) | [dark](./dark/40-sheet-meeting-templates.png) | [ultra-dark](./ultra-dark/40-sheet-meeting-templates.png) |
| 41-sheet-cleanup-prompts | Cleanup presets sheet, the built-in preset | 1006x560 | - | [light](./light/41-sheet-cleanup-prompts.png) | [dark](./dark/41-sheet-cleanup-prompts.png) | [ultra-dark](./ultra-dark/41-sheet-cleanup-prompts.png) |
| 42-sheet-new-contact | New contact sheet, empty | 430x265 | - | [light](./light/42-sheet-new-contact.png) | [dark](./dark/42-sheet-new-contact.png) | [ultra-dark](./ultra-dark/42-sheet-new-contact.png) |
| 43-sheet-speaker-assignment | Name a speaker sheet, three people to pick from | 300x300 | - | [light](./light/43-sheet-speaker-assignment.png) | [dark](./dark/43-sheet-speaker-assignment.png) | [ultra-dark](./ultra-dark/43-sheet-speaker-assignment.png) |
| 44-sheet-granola-import | Granola import sheet, the export guide | 620x360 | - | [light](./light/44-sheet-granola-import.png) | [dark](./dark/44-sheet-granola-import.png) | [ultra-dark](./ultra-dark/44-sheet-granola-import.png) |
| 45-sheet-iphone-pairing | iPhone pairing sheet with an invented code, waiting for the device | 430x357 | - | [light](./light/45-sheet-iphone-pairing.png) | [dark](./dark/45-sheet-iphone-pairing.png) | [ultra-dark](./ultra-dark/45-sheet-iphone-pairing.png) |
| 46-panel-global-search | Global search panel, nothing typed | 680x420 | - | [light](./light/46-panel-global-search.png) | [dark](./dark/46-panel-global-search.png) | [ultra-dark](./ultra-dark/46-panel-global-search.png) |
| 47-sheet-speaker-backfill | Review older meetings sheet, one meeting to review | 711x162 | - | [light](./light/47-sheet-speaker-backfill.png) | [dark](./dark/47-sheet-speaker-backfill.png) | [ultra-dark](./ultra-dark/47-sheet-speaker-backfill.png) |
| 48-notch-quill-listening | Notch instruction preview from Settings, Quill listening | 732x560 | - | [light](./light/48-notch-quill-listening.png) | [dark](./dark/48-notch-quill-listening.png) | [ultra-dark](./ultra-dark/48-notch-quill-listening.png) |
| 49-notch-live-instruction | Notch, a spoken instruction in progress | 420x130 | - | [light](./light/49-notch-live-instruction.png) | [dark](./dark/49-notch-live-instruction.png) | [ultra-dark](./ultra-dark/49-notch-live-instruction.png) |
| 50-notch-live-instruction-review | Notch, an instruction done and waiting for review | 420x182 | - | [light](./light/50-notch-live-instruction-review.png) | [dark](./dark/50-notch-live-instruction-review.png) | [ultra-dark](./ultra-dark/50-notch-live-instruction-review.png) |
| 51-recording-indicator-styles | Recording indicator style picker, Classic selected | 560x644 | - | [light](./light/51-recording-indicator-styles.png) | [dark](./dark/51-recording-indicator-styles.png) | [ultra-dark](./ultra-dark/51-recording-indicator-styles.png) |
| 52-quill-answer | Quill answer panel | 460x242 | - | [light](./light/52-quill-answer.png) | [dark](./dark/52-quill-answer.png) | [ultra-dark](./ultra-dark/52-quill-answer.png) |
| 53-feedback-pill-recording | Feedback capture pill, recording | 420x74 | - | [light](./light/53-feedback-pill-recording.png) | [dark](./dark/53-feedback-pill-recording.png) | [ultra-dark](./ultra-dark/53-feedback-pill-recording.png) |
| 54-feedback-pill-ready | Feedback capture pill, ready to copy | 420x68 | - | [light](./light/54-feedback-pill-ready.png) | [dark](./dark/54-feedback-pill-ready.png) | [ultra-dark](./ultra-dark/54-feedback-pill-ready.png) |
| 55-feedback-pill-failed | Feedback capture pill, failed | 420x68 | - | [light](./light/55-feedback-pill-failed.png) | [dark](./dark/55-feedback-pill-failed.png) | [ultra-dark](./ultra-dark/55-feedback-pill-failed.png) |

## Not captured

| Surface | Reason |
|---|---|
| Status bar menu and every AppKit menu (sort, filter, template, speaker label menus) | A menu draws only while AppKit tracks it open in a live menu session, which a hosted view cannot start |
| Onboarding steps 5 to 7 (dictation test, meeting summary, calendar access) | The view sends a later step back to Permissions while the test process lacks microphone access, which is real macOS state, not fixture data |
| The notch status bar while recording and dictating (`NotchStatusView`, `NotchIndicatorView`) | Both are private to `notch-indicator-controller.swift`, so the test target cannot build them |
| The floating meeting transcript panel (`FloatingMeetingTranscriptPanelView`) | Private to its file; the live transcript it hosts is drawn in screens 07 to 09 |
| Hover, pressed and keyboard focus looks of buttons and rows | Each control keeps them in its own `@State` or the focus system, which a still render cannot set |
| Native alerts, open and save panels, System Settings permission guides | AppKit draws them in their own windows outside the view tree |
| A live chat answer and a running agent terminal | Both need a model or a shell process, which the fixture does not start |
