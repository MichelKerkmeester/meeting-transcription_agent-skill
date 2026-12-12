---
title: "Today overview"
description: "The Today band at the top of the Meetings list shows every meeting of the current local day as a small card in time order, with a count line and a day line."
trigger_phrases:
  - "today overview"
  - "today band"
  - "meetings of today"
  - "join and transcribe card"
version: 1.0.0.0
---

# Today overview

## 1. OVERVIEW

The Today band at the top of the Meetings list shows every meeting of the current local day as a small card in time order, with a count line and a day line.

It spans the page under the search field, above the list and the detail pane, on the whole library and in a folder that has a meeting today, and takes the place of the "Coming Up" card.

---

## 2. HOW IT WORKS

`TodayOverviewLogic.overview` builds the band from two sources the app already holds: the meeting rows of the store and the visible upcoming events of the calendar monitor. `MeetingsListLogic.todayBandScope` decides where it shows. The whole library shows it every day, with the calendar events. A folder shows it only when the folder holds a meeting of today, with that folder's meetings and no calendar events, since an event belongs to no folder. A typed search hides it, in either scope. A meeting counts when its start time falls on the current local day; the day ends at local midnight. A meeting that is recording counts while it is live, even when it started before midnight, unless it started more than 24 hours ago. An upcoming event counts when it starts today and has not ended, is not an all-day event, and no meeting of today already carries its calendar event or occurrence. The cards sort by start time.

The header reads "Today" with the weekday, day and month, and a count line such as "2 recorded · 1 live · 3 coming up" that leaves out the parts that are zero, with "jump to today" and its Command-T key cap on the right. When nothing more is coming up today, the line names the first event of a later day, as "Next: Title, tomorrow 9:30".

Every card is three lines on the card surface with a Slate edge and a 10 point radius: a gray time line, the title and a footer. A recorded card reads "9:30 · 22m", its title and a status tag ("Notes ready", "Processing", "Note" or "Failed"), and is drawn a little dimmer. The live card has a coral edge on a faint coral fill, a coral time line such as "14:10 · live 12m", a "● Recording" tag and "Stop" with the Command-period key cap of the Meeting menu's Stop Recording item; a narrow card keeps only the key cap. An upcoming card reads "15:00 to 15:30", its title and its primary action from `TodayEventPrimary` with the Return key cap, and the first one still to come has a brighter edge. VoiceOver still reads the countdown ("in 45 min"). With a meeting link and nothing recording it is the join default action from Settings, such as "Join & Transcribe". While a recording runs or starts no second one can begin, so the card keeps the part of the default that does not record: a "Join & Transcribe" or "Join Only" default offers "Join Only", and a "Transcribe Only" default offers "Add to meetings". An event without a link offers "Add to meetings". The action panel follows the same rule and lists no join action that would record while a recording runs.

A row holds as many cards as stay at least 132 points wide (`TodayOverviewBand.columns`), never more than the day has and at least five columns, so a normal day is one row and a busy day wraps onto more. A thin 4 point day line under them spans the hours from 8:00 to 18:00, widened to whole hours so every card and the current time fit, with one mark per meeting and the current time as a coral tick, and no hour labels. The band redraws every minute.

A click selects a card, a double click or Return runs its primary action. The band is the first section of the keyboard selection, so the arrow keys reach the cards before the rows, though the list opens on its first row; Command-T selects the first card. A day with nothing shows one quiet line, "Nothing today yet", with the next event after it when there is one.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/meetings-today-overview.swift` | Handler | line 71: TodayOverviewLogic groups the day into recorded, live and upcoming cards and builds the count line and the day line |
| `native/muesli-native/sources/muesli-native-app/meetings-today-overview.swift` | Handler | line 261: TodayOverviewBand draws the header, the cards and the day line |
| `native/muesli-native/sources/muesli-native-app/meetings-view.swift` | Handler | line 748: todayBand feeds the band from the meeting rows and the calendar events and handles its selection |
| `native/muesli-native/sources/muesli-native-app/app-state.swift` | Shared | `visibleUpcomingCalendarEvents` holds the calendar events the band reads |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/meetings-list-layout-tests.swift` | Automated test | Checks the grouping, the order, the count line, the empty day, the day boundary at local midnight, a live recording across midnight and a busy day |
| `native/muesli-native/tests/muesli-tests/meeting-detail-chrome-tests.swift` | Automated test | Checks where the band shows: the library, a folder with a meeting today, and never during a search |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/today-overview.md`
- Origin: fork-added (raycast-layout-pilot)

Related references:
- [meetings-screen.md](meetings-screen.md) - The Meetings list the band sits on
- [meetings-list-keyboard.md](meetings-list-keyboard.md) - Keyboard selection, the action bar and the action panel
- [../meeting-detection/meeting-join-action.md](../meeting-detection/meeting-join-action.md) - The join default action an upcoming card runs
