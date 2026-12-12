---
title: "Muesli screen captures"
description: "Every page, sheet and floating surface of the installed Muesli build, drawn from invented fixture data in its one Dark appearance, with the commit, the build and the time they were taken."
trigger_phrases:
  - "muesli screen captures"
  - "muesli screenshots"
  - "muesli app screenshots"
importance_tier: "normal"
contextType: "reference"
version: 1.0.0.0
---

# Muesli screen captures

Head: c0cfee822dee559a185ea75f14206da93b5195f9
tree: that commit plus the Dark-only change (Light, Follow System and Ultra Dark removed; Dark aligned with the Raycast Style Reference), which sits uncommitted beside these pictures; the app code was built and signed to a staging folder, not installed
app: Muesli 0.8.6 (the fork), drawn in the test host at 100 percent zoom, 1x pixels
installed: not this tree: /Applications/Muesli.app is the build of 238dac2, which still has the three removed modes, so these pictures show the Dark-only change before it is installed
taken: 2026-12-11, one run from 12:45 to 12:50 UTC
font: Inter, bundled with the app; SF Symbols for glyphs
window: skipped

This set shows the tree named above, with the one Dark appearance styled from the Raycast Style Reference in `muesli-app/design-system/styles/`. That tree is not installed yet. It holds 71 screen states, each drawn with the window in the dark appearance, the only one muesli has. The [contact sheet](./contact-sheet.html) shows every published picture on one page, the screens and the components.

Every picture is drawn from code by the render suite `ScreenshotReferenceRenderTests`, in `muesli-app/native/muesli-native/tests/muesli-tests/screenshot-reference-render-tests.swift`. It hosts each view in a borderless window with the theme's appearance, over a temporary store and config seeded with invented meetings, people, dictations and dictionary words, and keeps the first render that repeats pixel for pixel. No window of the running app was captured, so no real meeting, person or setting appears. The suite refuses to run while the home folder is the real one, so a view that scans the home folder reads an empty temporary home instead. It is off in the normal gate and runs only with `MUESLI_SCREENSHOT_RENDER=1`.

To redraw the pictures, run this from the system folder. It writes `screens/dark/`, `components/dark/` and a `manifest.tsv` into this folder:

```bash
H=$(mktemp -d); C="$HOME/Library/Caches/muesli-fork"
rsync -a --delete --filter='P native/muesli-native/local-vqe/lib/' --exclude=/fork/ muesli-app/ "$C/src/" \
  && CFFIXED_USER_HOME="$H" MUESLI_SCREENSHOT_RENDER=1 MUESLI_SCREENSHOT_ROOT="$PWD/muesli-app/assets/screenshots" \
     swift test --package-path "$C/src/native/muesli-native" --scratch-path "$C/spm/test" --filter ScreenshotReferenceRenderTests
```

The two index files and the contact sheet are written from that manifest by `build_index.py`, which the change that added this set keeps in its spec folder (`specs/personal/muesli/010-app-fork-improvements/037-screenshot-reference/scratch/build_index.py`, gitignored with the personal specs; the Dark-only copy sits in `039-dark-only-raycast/scratch/`), and `check_set.py` beside it checks the links, the counts and that no picture is blank. The manifest is moved out of this folder after that.

Folder: `dark/`, one picture per state. Main window pages are 1225 by 800 points, the size the UI build checked its pages at. A name ending in `-full` is the same state drawn at the page's whole height, so a long page shows in one picture. Sheets and floating surfaces are drawn at their own size.

The fixtures carry fixed dates in October 2025, so the lists group by those days and the Insights heatmap, which counts back from today, stays empty. The Today band fixtures pin their own moment, so its cards do not move between runs. The About page reads the version from the app bundle; the test host has none, so it shows its fallback `v0.2.0` where the installed app shows 0.8.6. The permission rows of Settings, General and the onboarding permission step show the access macOS gives the test process, not the app's own grants. The Welcome step shows a plain folder icon because the test host has no app icon.

A picture marked moving in the table never drew the same pixels twice in a row, for example because a spinner turns, so it shows one frame of the motion. This set has 0 such pictures.

| Shot | State | Size | Moving | Picture |
|---|---|---|---|---|
| 01-meetings-list | Meetings list: a bare search bar, the Today band across the page, one-line rows with the first selected, the detail pane and the action bar with Move | 1225x800 | - | [dark](./dark/01-meetings-list.png) |
| 01b-meetings-action-panel | Meetings list with the action panel open for the selected meeting | 1225x800 | - | [dark](./dark/01b-meetings-action-panel.png) |
| 01c-meetings-chat-panel | Meetings list with the chat composer opened over the action bar by Command-J | 1225x800 | - | [dark](./dark/01c-meetings-chat-panel.png) |
| 01d-meetings-narrow | Meetings list in a narrow window, the detail pane hidden | 860x760 | - | [dark](./dark/01d-meetings-narrow.png) |
| 02-meetings-today | Today band with two recorded meetings, the live recording and three events coming up in one row of cards; their times count from a fixed moment | 1225x800 | - | [dark](./dark/02-meetings-today.png) |
| 02b-meetings-today-quiet-day | Today band on a day with nothing yet, naming the next event | 1225x800 | - | [dark](./dark/02b-meetings-today-quiet-day.png) |
| 02c-meetings-today-folder | A folder with a meeting today shows its own Today band, without calendar events | 1225x800 | - | [dark](./dark/02c-meetings-today-folder.png) |
| 03-meetings-empty | Meetings list with no meetings | 1225x800 | - | [dark](./dark/03-meetings-empty.png) |
| 04-meeting-notes | A finished meeting open on its notes: the one-line header with the switch key caps, the full-width document and the action bar | 1225x800 | - | [dark](./dark/04-meeting-notes.png) |
| 04b-meeting-action-panel | A finished meeting with the action panel open on every former header action | 1225x800 | - | [dark](./dark/04b-meeting-action-panel.png) |
| 04c-meeting-chat-panel | A finished meeting with the composer floating over the action bar by Command-J | 1225x800 | - | [dark](./dark/04c-meeting-chat-panel.png) |
| 05-meeting-transcript | A finished meeting with no notes, open on its transcript | 1225x800 | - | [dark](./dark/05-meeting-transcript.png) |
| 06-meeting-player | A finished meeting with a saved recording and its player | 1225x800 | - | [dark](./dark/06-meeting-player.png) |
| 07-meeting-recording-side-by-side | A meeting recording live, notes and live transcript side by side | 1225x800 | - | [dark](./dark/07-meeting-recording-side-by-side.png) |
| 08-meeting-recording-narrow | A meeting recording live in a narrow window, one pane with the Notes and Live switch | 860x760 | - | [dark](./dark/08-meeting-recording-narrow.png) |
| 09-meeting-recording-paused | A meeting recording, paused | 1225x800 | - | [dark](./dark/09-meeting-recording-paused.png) |
| 10-meeting-processing | A meeting that stopped recording and is being processed | 1225x800 | - | [dark](./dark/10-meeting-processing.png) |
| 11-search-results | Search typed in the main window, the meetings and dictations that match | 1225x800 | - | [dark](./dark/11-search-results.png) |
| 12-people | People page with three people, two with confirmed voices | 1225x800 | - | [dark](./dark/12-people.png) |
| 12-people-full | People page with three people, two with confirmed voices, the whole page | 1225x1130 | - | [dark](./dark/12-people-full.png) |
| 13-people-empty | People page with nobody yet | 1225x800 | - | [dark](./dark/13-people-empty.png) |
| 14-timeline | Timeline: search on top, the figures in one gray line, one-line rows by day and the action bar with its notice | 1225x800 | - | [dark](./dark/14-timeline.png) |
| 14b-timeline-action-panel | Timeline with the action panel open for the selected activity | 1225x800 | - | [dark](./dark/14b-timeline-action-panel.png) |
| 15-dictations | Dictations: eight one-line dictations under the search field, Return to copy | 1225x800 | - | [dark](./dark/15-dictations.png) |
| 15b-dictations-action-panel | Dictations with the action panel open: copy, paste to the front app, details and delete | 1225x800 | - | [dark](./dark/15b-dictations-action-panel.png) |
| 15c-dictations-sync-notice | Dictations once app formatting is skipped: the iPhone sync notice in the action bar | 1225x800 | - | [dark](./dark/15c-dictations-sync-notice.png) |
| 16-dictations-empty | Dictations page with none yet | 1225x800 | - | [dark](./dark/16-dictations-empty.png) |
| 17-dictionary | Dictionary with six words, replacements and tags | 1225x800 | - | [dark](./dark/17-dictionary.png) |
| 18-dictionary-empty | Dictionary with no words | 1225x800 | - | [dark](./dark/18-dictionary-empty.png) |
| 19-chat | Chat page, Chat face with no conversation yet | 1225x800 | - | [dark](./dark/19-chat.png) |
| 20-chat-terminal | Chat page, Terminal face before Start | 1225x800 | - | [dark](./dark/20-chat-terminal.png) |
| 21-insights | Insights page | 1225x800 | - | [dark](./dark/21-insights.png) |
| 21-insights-full | Insights page, the whole page | 1225x1790 | - | [dark](./dark/21-insights-full.png) |
| 22-shortcuts | Shortcuts page | 1225x800 | - | [dark](./dark/22-shortcuts.png) |
| 22-shortcuts-full | Shortcuts page, the whole page | 1225x1140 | - | [dark](./dark/22-shortcuts-full.png) |
| 23-about | About page | 1225x800 | - | [dark](./dark/23-about.png) |
| 23-about-full | About page, the whole page | 1225x1430 | - | [dark](./dark/23-about-full.png) |
| 24-time-turner | Time Turner page, experimental and off | 1225x800 | - | [dark](./dark/24-time-turner.png) |
| 25-vidshots | Vidshots page, experimental, none yet | 1225x800 | - | [dark](./dark/25-vidshots.png) |
| 26-settings-general | Settings, General section | 1225x800 | - | [dark](./dark/26-settings-general.png) |
| 26-settings-general-full | Settings, General section, the whole page | 1225x1320 | - | [dark](./dark/26-settings-general-full.png) |
| 27-settings-dictation | Settings, Dictations section | 1225x800 | - | [dark](./dark/27-settings-dictation.png) |
| 27-settings-dictation-full | Settings, Dictations section, the whole page | 1225x1180 | - | [dark](./dark/27-settings-dictation-full.png) |
| 28-settings-meetings | Settings, Meetings section | 1225x800 | - | [dark](./dark/28-settings-meetings.png) |
| 28-settings-meetings-full | Settings, Meetings section, the whole page | 1225x2550 | - | [dark](./dark/28-settings-meetings-full.png) |
| 29-settings-appearance | Settings, Appearance section | 1225x800 | - | [dark](./dark/29-settings-appearance.png) |
| 29-settings-appearance-full | Settings, Appearance section, the whole page | 1225x1000 | - | [dark](./dark/29-settings-appearance-full.png) |
| 30-settings-experimental | Settings, Experimental section | 1225x800 | - | [dark](./dark/30-settings-experimental.png) |
| 30-settings-experimental-full | Settings, Experimental section, the whole page | 1225x1090 | - | [dark](./dark/30-settings-experimental-full.png) |
| 31-models-dictation | Models page, Dictation category | 1225x800 | - | [dark](./dark/31-models-dictation.png) |
| 31-models-dictation-full | Models page, Dictation category, the whole page | 1225x1900 | - | [dark](./dark/31-models-dictation-full.png) |
| 32-models-streaming | Models page, Live Meetings category | 1225x800 | - | [dark](./dark/32-models-streaming.png) |
| 33-models-postprocessing | Models page, Cleanup category | 1225x800 | - | [dark](./dark/33-models-postprocessing.png) |
| 33-models-postprocessing-full | Models page, Cleanup category, the whole page | 1225x1240 | - | [dark](./dark/33-models-postprocessing-full.png) |
| 34-models-quill | Models page, Quill category | 1225x800 | - | [dark](./dark/34-models-quill.png) |
| 35-models-cotypist | Models page, Cotypist category | 1225x800 | - | [dark](./dark/35-models-cotypist.png) |
| 36-onboarding-welcome | Onboarding, step 1 of 7 (welcome), for dictation and meetings | 640x520 | - | [dark](./dark/36-onboarding-welcome.png) |
| 37-onboarding-model | Onboarding, step 2 of 7 (model), for dictation and meetings | 640x520 | - | [dark](./dark/37-onboarding-model.png) |
| 38-onboarding-hotkey | Onboarding, step 3 of 7 (hotkey), for dictation and meetings | 640x520 | - | [dark](./dark/38-onboarding-hotkey.png) |
| 39-onboarding-permissions | Onboarding, step 4 of 7 (permissions), for dictation and meetings | 640x520 | - | [dark](./dark/39-onboarding-permissions.png) |
| 40-sheet-meeting-templates | Meeting templates sheet, no custom template yet | 760x520 | - | [dark](./dark/40-sheet-meeting-templates.png) |
| 41-sheet-cleanup-prompts | Cleanup presets sheet, the built-in preset | 1006x560 | - | [dark](./dark/41-sheet-cleanup-prompts.png) |
| 42-sheet-new-contact | New contact sheet, empty | 430x265 | - | [dark](./dark/42-sheet-new-contact.png) |
| 43-sheet-speaker-assignment | Name a speaker sheet, three people to pick from | 300x300 | - | [dark](./dark/43-sheet-speaker-assignment.png) |
| 44-sheet-granola-import | Granola import sheet, the export guide | 620x360 | - | [dark](./dark/44-sheet-granola-import.png) |
| 45-sheet-iphone-pairing | iPhone pairing sheet with an invented code, waiting for the device | 430x357 | - | [dark](./dark/45-sheet-iphone-pairing.png) |
| 46-panel-global-search | Global search panel, nothing typed: the scope chip right of the field and the action bar with Close | 780x580 | - | [dark](./dark/46-panel-global-search.png) |
| 46b-panel-global-search-results | Global search panel, one-line results for a typed word grouped by kind, with kind icons and tinted matches | 780x580 | - | [dark](./dark/46b-panel-global-search-results.png) |
| 46c-panel-global-search-actions | Global search panel, results with the action panel open | 780x580 | - | [dark](./dark/46c-panel-global-search-actions.png) |
| 47-sheet-speaker-backfill | Review older meetings sheet, one meeting to review | 711x162 | - | [dark](./dark/47-sheet-speaker-backfill.png) |
| 48-notch-quill-listening | Notch instruction preview from Settings, Quill listening | 732x560 | - | [dark](./dark/48-notch-quill-listening.png) |
| 49-notch-live-instruction | Notch, a spoken instruction in progress | 420x130 | - | [dark](./dark/49-notch-live-instruction.png) |
| 50-notch-live-instruction-review | Notch, an instruction done and waiting for review | 420x182 | - | [dark](./dark/50-notch-live-instruction-review.png) |
| 51-recording-indicator-styles | Recording indicator style picker, Classic selected | 560x644 | - | [dark](./dark/51-recording-indicator-styles.png) |
| 52-quill-answer | Quill answer panel | 460x242 | - | [dark](./dark/52-quill-answer.png) |
| 53-feedback-pill-recording | Feedback capture pill, recording | 420x74 | - | [dark](./dark/53-feedback-pill-recording.png) |
| 54-feedback-pill-ready | Feedback capture pill, ready to copy | 420x68 | - | [dark](./dark/54-feedback-pill-ready.png) |
| 55-feedback-pill-failed | Feedback capture pill, failed | 420x68 | - | [dark](./dark/55-feedback-pill-failed.png) |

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
