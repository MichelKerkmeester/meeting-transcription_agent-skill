---
title: "Share insights"
description: "The share sheet renders the current insights snapshot as a fixed-size card that a person can copy, save as PNG or send through the system share picker."
trigger_phrases:
  - "share insights"
  - "share your activity"
  - "save png"
  - "copy image"
  - "insights share card"
version: 1.0.0.0
---

# Share insights

## 1. OVERVIEW

The share sheet renders the current insights snapshot as a fixed-size card that a person can copy, save as PNG or send through the system share picker.

A person opens it with the "Share" button in the Insights header. The sheet shows the card preview before any action.

---

## 2. HOW IT WORKS

The header reads "Share your activity" with the subtitle "A private snapshot with no transcripts or account details". A "Done" button closes the sheet. The preview is drawn by `InsightsShareRenderer` at 1200 by 630, the value of its `size` constant.

`InsightsShareRenderer` builds the card with `ImageRenderer`. The card shows the range label, the selected dictation words under "WORDS DICTATED", the meeting words and a row with "MEETINGS", "DICTATION WPM", "CURRENT STREAK" and "LONGEST STREAK". It also shows the muesli mark, "Private by design. Made on this Mac." and "muesli.works".

The buttons are "Copy Image", "Save PNG" and "Share…". Copy writes the image to the pasteboard. Save opens `NSSavePanel` for a PNG and reports "The image couldn’t be saved" when the write fails. "Share…" hands the image to `NSSharingServicePicker`. `showConfirmation` clears a "Copied" or "Saved" confirmation after 2 seconds. All three actions stay disabled until the image exists.

---

## 3. SOURCE FILES

### Implementation

| File | Layer | Role |
|---|---|---|
| `native/muesli-native/sources/muesli-native-app/insights-share-view.swift` | Handler | line 11: InsightsShareSheet declares the sheet, the renderer and the PNG writer |
| `native/muesli-native/sources/muesli-native-app/insights-view.swift` | Handler | The "Share" button presents the sheet with the snapshot and range label |
| `native/muesli-native/sources/muesli-core/storage-models.swift` | Shared | `InsightsSnapshot` supplies the card numbers |

### Validation And Tests

| File | Type | Role |
|---|---|---|
| `native/muesli-native/tests/muesli-tests/insights-tests.swift` | Automated test | Checks the card renders at a fixed size and a write failure returns a message |

---

## 4. SOURCE METADATA

- Group: Search and insights
- Canonical catalog source: `feature-catalog.md`
- Feature file path: `search-and-insights/insights-share.md`
- Origin: upstream

Related references:
- [insights.md](insights.md) - Shows the figures on the share card
- [contribution-milestone.md](contribution-milestone.md) - Offers social sharing for a word milestone
