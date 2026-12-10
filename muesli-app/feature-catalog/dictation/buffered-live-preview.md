---
title: "Watch text appear"
description: "Buffered live dictation writes committed text into the focused app while the user speaks, before the final transcript replaces it."
trigger_phrases:
  - "watch text appear"
  - "buffered live dictation"
  - "live preview during dictation"
  - "watch text appear during hands-free mode"
version: 1.0.0.0
---

# Watch text appear

## 1. OVERVIEW

Buffered live dictation writes committed text into the focused app while the user speaks, before the final transcript replaces it.

The user turns on the "Watch text appear during hands-free mode" switch in the "Dictations" screen.

---

## 2. HOW IT WORKS

The switch writes `enableBufferedLiveDictation`. It is available for the local provider and for a Parakeet, Whisper or Bodhan model, and the app asks for the model to be downloaded first. When the user starts a hands-free paste session, `beginBufferedDictationIfNeeded` captures the frontmost app as a `LiveDictationTextTarget` and starts a buffered transcription session. Audio received while the target is being captured stays queued and is replayed in order.

Recognition sends `BufferedTranscriptionUpdate` values to the `offer` method of `BufferedDictationPreviewDelivery`. The delivery keeps only the newest pending update, sends one write at a time and passes committed text with an empty tail, so a revised hypothesis never rewrites visible text. `close` drops pending previews.

When the user stops, `finishStandardDictationStop` closes the delivery and `deliver` from `BufferedDictationFinalizer` writes the final transcript through the same target. If that write fails, the app saves the transcript to History and warns that live insertion stopped. When the save fails as well, or the privacy setting does not permit it, an alert shows the text instead. When no supported target exists, the app reports that live updates are unavailable and uses the normal paste path.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/buffered-dictation-preview-delivery.swift` | Handler | line 10: BufferedDictationPreviewDelivery keeps one pending preview per revision and delivers committed text one write at a time |
| `native/muesli-native/sources/muesli-native-app/muesli-controller.swift` | Handler | line 13740: beginBufferedDictationIfNeeded captures the target app and connects the buffered session and delivery |
| `native/muesli-native/sources/muesli-native-app/live-dictation-text-target.swift` | Shared | Writes and rewrites the owned text range in the focused editor |
| `native/muesli-native/sources/muesli-native-app/buffered-dictation-finalizer.swift` | Shared | BufferedDictationFinalizer.deliver writes the final transcript through the live target |
| `native/muesli-native/sources/muesli-native-app/muesli-settings-definitions.swift` | Handler | Defines the `buffered_live_dictation` switch and its model requirements |
| `native/muesli-native/sources/muesli-native-app/settings-view.swift` | Handler | Shows the switch beside the dictation model in the "Dictations" screen |
| `native/muesli-native/sources/muesli-native-app/models.swift` | Shared | Stores `enableBufferedLiveDictation` and declares `supportsBufferedLiveTranscription` |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/buffered-dictation-preview-delivery-tests.swift` | Automated test | Covers committed-only delivery, the pending queue and the close path |

---

## 4. SOURCE METADATA

- Group: Dictation
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `dictation/buffered-live-preview.md`
- Origin: upstream

Related references:
- [streaming-dictation.md](streaming-dictation.md) - Text at the cursor from a streaming model
- [dictation-paste.md](dictation-paste.md) - Place the finished transcript in the target app
