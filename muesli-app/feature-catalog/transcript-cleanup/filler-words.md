---
title: "Filler word removal"
description: "The app drops spoken fillers such as uh and um from dictation text and from meeting transcripts."
trigger_phrases:
  - "filler word removal"
  - "remove um and uh"
  - "filler words"
  - "remove fillers from dictation"
version: 1.0.0.0
---

# Filler word removal

## 1. OVERVIEW

The app drops spoken fillers such as uh and um from dictation text and from meeting transcripts.

Every user gets this step. It has no setting, so the only way to see its effect is to compare the spoken words with the inserted text.

---

## 2. HOW IT WORKS

`FillerWordFilter.apply` removes two kinds of material from a text. It first deletes the multi-word phrases listed in `fillerPhrases`, comparing without regard to case. It then splits the remaining text on single spaces and drops every word that matches an entry of `fillers`. The entries cover uh, um, hmm, ah, err and the comma forms of a few of them.

After the removal the filter collapses repeated spaces, trims the ends and capitalizes the first letter when it is lowercase. The word er is deliberately absent from `fillers` so that the Norwegian and Danish verb survives.

`finalizeDictationTranscript` calls `removeFillersWithLogging` whenever the cleanup step returns no result, so a dictation that skips the model still loses its fillers. A meeting transcript made from recorded audio passes through `cleanMeetingTranscript`, which removes engine artifacts and then fillers. A chunk whose final text comes from the live caption backend is used as it is. The streamed Nemotron stop applies `FillerWordFilter.apply` to its final text, except when the session recovered from a failure and keeps every word it heard.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/filler-word-filter.swift` | Shared | line 9: FillerWordFilter holds the filler lists and rewrites the text |
| `native/muesli-native/sources/muesli-native-app/transcription-runtime.swift` | Handler | line 1748: removeFillers applies the filter to a dictation or meeting transcript and keeps the segments |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 14484: finishNemotronStreamingStop filters the final text of a streamed dictation |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/filler-word-filter-tests.swift` | Automated test | Checks removal of uh, um and hmm, the surviving er, the collapsed spaces and the capitalized first letter |

---

## 4. SOURCE METADATA

- Group: Transcript cleanup
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `transcript-cleanup/filler-words.md`
- Origin: upstream

Related references:
- [transcript-cleanup.md](transcript-cleanup.md) - Sends the transcript to a model and keeps the raw words when it fails
- [app-formatting.md](app-formatting.md) - Changes capitalization and the final period per app
