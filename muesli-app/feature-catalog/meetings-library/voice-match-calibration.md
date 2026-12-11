---
title: "Voice match calibration"
description: "The People page replays every automatic naming threshold over the confirmed voice samples and shows how often each one named them right, wrong or not at all."
trigger_phrases:
  - "voice match calibration"
  - "calibration of voice thresholds"
  - "speaker naming rates"
  - "threshold table for voice matches"
version: 1.0.0.0
---

# Voice match calibration

## 1. OVERVIEW

The People page replays every automatic naming threshold over the confirmed voice samples and shows how often each one named them right, wrong or not at all.

A user meets it in the "Calibration" section of the People page, below "Voices", "Unnamed voices" and "Older meetings", and only while no single person is open.

---

## 2. HOW IT WORKS

The "Calibration" card opens with a line that gives the number of confirmed samples and the number of meetings they come from, then says that each meeting is held out once and named from the others. Below the line a grid holds one row per threshold and four columns. The columns are "Threshold", "Right", "Wrong" and "No name". The thresholds come from a fixed list of eight values, from 0.40 to 0.75 in steps of 0.05, and each one prints with two decimals. Each rate prints as a whole percentage, rounded on its own, so the three rates of a row need not add up to 100.

Every confirmed sample of every person with a stored voice goes into the replay with the meeting it came from. Each meeting is held out in turn, the samples of the other meetings teach the matcher, and then the held-out samples are named once for each threshold. That value stands in for both the suggestion threshold and the automatic naming threshold, and the replay uses the current match margin and the current speech lengths. A sample named with the person it was taught as counts under "Right". A sample named with another person counts under "Wrong". A sample the pass left unnamed counts under "No name", and that covers a weak score, a close second, a sample too short to name, a sample with no stored voice of the same model and a weaker sample of a person another label already took. The three rates are those counts over the total of the row, so every sample lands in exactly one column.

The row whose threshold sits within a small tolerance of the current automatic naming threshold is drawn in the accent color and carries the word "Current" in a fifth cell, and the line under the grid reads "The row marked Current is the automatic naming threshold. Rates count samples, never names." Until the People list has been read, and while people with voices wait for their first replay, the card shows a small progress indicator. When the stored samples come from fewer than two meetings, the card shows only "Calibration needs confirmed voice samples from at least two meetings." A calibration read that fails, a failed first People read, and a forget whose re-read fails all show "Calibration could not be computed." instead, so the card never blames a shortage of meetings for a read that did not happen and never waits for a replay that will not start. A replay that works again takes back the page note an earlier failed replay left. The card shows two totals and the rates, and no name, no contact and no voice vector. It reads the current settings and changes none of them. The numbers are recomputed when the list of people changes and cleared when voices are forgotten.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/people-view.swift` | Handler | line 268: calibrationSection draws the "Calibration" card, its notes and the rate grid |
| `native/muesli-native/sources/muesli-native-app/people-view-model.swift` | Handler | line 416: loadCalibration replays the thresholds over every confirmed sample off the main actor and keeps only the summary |
| `native/muesli-native/sources/muesli-native-app/people-view-model.swift` | Handler | line 106: calibrationSteps lists the thresholds the table replays |
| `native/muesli-native/sources/muesli-core/speaker-threshold-calibration.swift` | Shared | line 79: leaveOneMeetingOut holds each meeting out in turn and counts the right, wrong and unnamed samples of every step |
| `native/muesli-native/sources/muesli-core/speaker-voiceprint-matcher.swift` | Shared | line 140: match scores the held-out samples against the people of the other meetings and decides which name each one gets |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/speaker-threshold-calibration-tests.swift` | Automated test | Checks one row per step, the counts each step keeps, empty inputs, a clear voice named right, a high threshold that leaves voices unnamed, a confusable voice counted wrong, a meeting that never teaches its own samples, a foreign model key that never matches, rates that add to one and a row that holds counts only |
| `native/muesli-native/tests/muesli-tests/people-view-model-tests.swift` | Automated test | The "Calibration reports counts without names" test checks the step count, the counts at loose and strict thresholds and that no person name reaches the summary |

---

## 4. SOURCE METADATA

- Group: Meetings library
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `meetings-library/voice-match-calibration.md`
- Origin: fork-added (people-page)

Related references:
- [people-page.md](people-page.md) - The page that carries the "Calibration" section
- [voice-samples.md](voice-samples.md) - The confirmed samples the table counts
- [../meeting-recording/automatic-speaker-naming.md](../meeting-recording/automatic-speaker-naming.md) - The naming pass whose thresholds the table replays
